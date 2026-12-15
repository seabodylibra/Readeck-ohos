"""Exercise the actual article sanitizer and selection code in an isolated Edge profile."""
from pathlib import Path
import re
import subprocess
import tempfile

source = (Path(__file__).resolve().parents[1] / 'entry/src/main/ets/Reader.ets').read_text(encoding='utf8')
render = re.search(r'const RENDER = `(.*?)`', source, re.S)[1]
if not __debug__:
    raise SystemExit("Enable assertions")
with tempfile.TemporaryDirectory(prefix="rd-reader-") as tmp:
    path = Path(tmp) / 'reader.html'
    path.write_text("""<!doctype html><meta charset="utf-8"><main></main>
<textarea hidden>&lt;p onclick="forbidden()">中🌲文&lt;/p>&lt;script>forbidden()&lt;/script>
&lt;iframe src="about:blank">&lt;/iframe>&lt;img alt="说明" onerror="forbidden()">
&lt;a href="about:blank" style="color:red">链接&lt;/a></textarea>
<script>window.onerror=(m,u,l)=>document.body.textContent=m+" line "+l; </script><script>""" + render + """;
const root = document.querySelector('main');
const node = root.querySelector('p').firstChild;
const r = document.createRange();
r.setStart(node,1);
r.setEnd(node,3);
getSelection().addRange(r);
const result = JSON.parse(window.captureRange());
const valid = result.start_offset === 1 && result.end_offset === 2 &&
  result.start_selector === '/p[1]' && result.end_selector === '/p[1]' &&
  !root.querySelector('script, iframe, img, [onclick], [href], [style]') &&
  root.textContent.includes('说明');
document.body.textContent = valid ? 'RD_PASS' : 'RD_FAIL';
</script>""", encoding='utf8')
    edge = Path(r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe')
    out = subprocess.run([edge, '--headless=new', '--no-first-run', '--disable-background-networking',
                          '--disable-sync', '--disable-extensions', '--no-default-browser-check',
                          '--host-resolver-rules=MAP * ~NOTFOUND', '--user-data-dir=' + str(Path(tmp)/'profile'),
                          '--dump-dom', path.as_uri()], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                         timeout=40, check=True, creationflags=subprocess.CREATE_NO_WINDOW)
    assert re.search(rb'<body>RD_PASS\s*</body>', out.stdout), out.stdout[:450]
    print("PASS reader DOM sanitization, image alternative, XPath and Unicode offsets")
