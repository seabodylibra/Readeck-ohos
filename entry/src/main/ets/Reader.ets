// SPDX-License-Identifier: GPL-3.0-only
import { webview } from '@kit.ArkWeb'

// Only the trusted shell enters the live document. Parse the escaped payload in
// an inert template and construct fresh elements without source attributes.
const RENDER = `(() => {
  const source = document.querySelector('textarea');
  if (!source) return;
  const fragment = document.createElement('template');
  fragment.innerHTML = source.value;
  source.remove();
  const allowed = new Set(('article section header footer main aside div p span a abbr b i em u strong ' +
    'small del ins s sub sup code pre kbd ul ol li dl dt dd blockquote br hr h1 h2 h3 h4 h5 h6 ' +
    'table thead tbody tfoot tr th td caption figure figcaption time cite q ruby rt mark rd-annotation').split(' '));
  const omit = new Set('script style link meta base object iframe svg math noscript template'.split(' '));
  function copy(from,to) {
    for (const n of from.childNodes) {
      if (n.nodeType === 3) { to.append(n.data); continue; }
      if (n.nodeType !== 1 || omit.has(n.localName)) continue;
      if (n.localName === 'img') { to.append(n.getAttribute('alt') || ''); continue; }
      const child = document.createElement(allowed.has(n.localName) ? n.localName : 'span');
      if (n.localName === 'rd-annotation') {
        const color = n.getAttribute('data-annotation-color');
        if (['blue','green','pink','red','purple'].includes(color)) child.className = color;
      }
      to.append(child);
      copy(n,child);
    }
  }
  const root = document.querySelector('main');
  copy(fragment.content,root);
  window.readPercent = () => {
    const max = document.documentElement.scrollHeight - innerHeight;
    return max <= 0 ? 100 : Math.max(0,Math.min(100,Math.round(scrollY * 100 / max)));
  };
  window.advance = speed => {
    clearInterval(window.scroller);
    if (speed) window.scroller = setInterval(() => {
      scrollBy(0, speed);
      if (scrollY + innerHeight >= document.documentElement.scrollHeight - 1) clearInterval(window.scroller);
    }, 50);
  };
  function boundary(node, offset) {
    const el = node.nodeType === 1 ? node : node.parentElement;
    const prefix = document.createRange();
    prefix.setStart(el,0);
    prefix.setEnd(node,offset);
    const path=[];
    for(let item=el; item!==root; item=item.parentElement) {
      let index=1;
      for(let sib=item.previousElementSibling;sib;sib=sib.previousElementSibling) {
        if(sib.tagName===item.tagName) index++;
      }
      path.unshift(item.localName+'['+index+']');
    }
    return ['/'+path.join('/'),Array.from(prefix.toString()).length];
  }
  window.captureRange = () => {
    const sel=window.getSelection();
    if(!sel.rangeCount || sel.isCollapsed || !sel.toString().trim()) return '';
    const r=sel.getRangeAt(0);
    if(!root.contains(r.commonAncestorContainer)) return '';
    const a=boundary(r.startContainer,r.startOffset);
    const b=boundary(r.endContainer,r.endOffset);
    return JSON.stringify({start_selector:a[0],start_offset:a[1],end_selector:b[0],end_offset:b[1],color:'yellow'});
  };
})()`

@Component
export struct Reader {
  @Prop @Watch('load') html: string
  @Prop @Watch('resizeText') textScale: number
  @Prop progressValue: number = 0
  onSave: (percent: number) => void = (_percent: number) => {}
  onHighlight: (body: string) => void = (_body: string) => {}
  private controller: webview.WebviewController = new webview.WebviewController()
  private attached: boolean = false
  @State notice: string = ''
  @State finding: boolean = false
  @State speed: number = 0

  private async savePlace(): Promise<void> {
    try {
      const percent = Number(await this.controller.runJavaScript('window.readPercent()'))
      if (Number.isInteger(percent) && percent >= 0 && percent <= 100) this.onSave(percent)
    } catch {
      this.notice = '未能读取当前位置'
    }
  }

  private resizeText(): void {
    if (this.attached) {
      this.controller.runJavaScript("document.body.style.fontSize='" + this.textScale + "px'").catch(() => {
        this.notice = '字号调整失败'
      })
    }
  }

  private load(): void {
    if (!this.attached) {
      return
    }
    this.notice = ''
    const text = this.html.replace(/&/g, '&amp;').replace(/</g, '&lt;')
    const shell = `<!doctype html><html><head><meta charset="utf-8">
      <meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; form-action 'none'; base-uri 'none'">
      <meta name="viewport" content="width=device-width,initial-scale=1">
      <style>
        :root{color-scheme:light dark}
        body{font: ${this.textScale}px/1.8 system-ui;overflow-wrap:anywhere;margin:0 auto;padding:0 18px;max-width:42em}
        pre{white-space:pre-wrap}blockquote{border-left:3px solid #84998d;margin:1em 0;padding-left:1em}
        a{color:#459e8c}rd-annotation{color:#151b1b;background:#ffe58d}
        .blue{background:#afd8ff}.green{background:#b1e4af}.pink,.red{background:#ffb7be}.purple{background:#dac1ff}
      </style></head><body><main></main><textarea hidden>${text}</textarea></body></html>`
    try {
      this.controller.loadData(shell, 'text/html', 'utf-8')
    } catch {
      this.notice = '正文加载失败'
    }
  }

  private async capture(): Promise<void> {
    try {
      let value = await this.controller.runJavaScript('window.captureRange()')
      if (value.startsWith('"')) {
        value = JSON.parse(value) as string
      }
      if (!value.startsWith('{')) {
        this.notice = '请长按选择正文'
        return
      }
      this.notice = ''
      this.onHighlight(value)
    } catch {
      this.notice = '请重新选择正文'
    }
  }

  build() {
    Column() {
      Web({ src: 'about:blank', controller: this.controller })
        .layoutWeight(1).width('100%')
        .blockNetwork(true).fileAccess(false).imageAccess(false).multiWindowAccess(false)
        .domStorageAccess(false).databaseAccess(false).darkMode(WebDarkMode.Auto)
        .onSearchResultReceive((event) => {
          if (event.isDoneCounting && this.finding) {
            this.notice = event.numberOfMatches ? (event.activeMatchOrdinal + 1) + ' / ' + event.numberOfMatches : '无匹配结果'
          }
        })
        .onOverrideUrlLoading((request) => !request.getRequestUrl().startsWith('data:'))
        .onControllerAttached(() => {
          this.attached = true
          this.load()
        })
        .onPageEnd(() => {
          const percent = this.progressValue > 0 && this.progressValue < 100 ? Math.floor(this.progressValue) : 0
          this.controller.runJavaScript(RENDER + ';scrollTo(0, (document.documentElement.scrollHeight-innerHeight)*' + percent + '/100)').catch(() => {
            this.notice = '正文解析失败'
          })
        })
      if (this.notice) {
        Text(this.notice).fontSize(13)
      }
      Row({ space: 6 }) {
        if (this.finding) {
          TextInput({ placeholder: '查找正文' }).layoutWeight(1)
            .onChange((text: string) => {
              if (text) this.controller.searchAllAsync(text)
              else this.controller.clearMatches()
            })
          Button('上一个').fontSize(13).onClick(() => this.controller.searchNext(false))
          Button('下一个').fontSize(13).onClick(() => this.controller.searchNext(true))
        } else {
          Button('高亮').fontSize(13).onClick(() => { this.capture() })
          Button('记进度').fontSize(13).onClick(() => { this.savePlace() })
          Button(this.speed ? '滚动 ×' + this.speed : '自动滚动').fontSize(13).onClick(() => {
            this.speed = (this.speed + 1) % 4
            this.controller.runJavaScript('window.advance(' + this.speed + ')').catch(() => {
              this.notice = '无法滚动'
            })
          })
        }
        Button(this.finding ? '关闭' : '查找').fontSize(13).onClick(() => {
          this.finding = !this.finding
          this.notice = ''
          if (!this.finding) this.controller.clearMatches()
        })
      }.padding(6)
    }.width('100%')
  }
}

