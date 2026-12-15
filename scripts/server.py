"""Run isolated tests against Readeck for Windows amd64. Python 3.11+."""
import hashlib
import http.client
import http.cookiejar
import json
import os
from pathlib import Path
import secrets
import socket
import subprocess
import sys
import tempfile
import time
import urllib.request

SHA = "6750261a33706c828feeab2d64655b9b6a76c7ad5c8e17973db569fc0b29fd00"
URL = "https://codeberg.org/readeck/readeck/releases/download/0.23.6/readeck-0.23.6-windows-amd64.exe"


def test(port, password, server):
    headers = {"Content-Type": "application/json", "Accept": "application/json"}

    def request(method, route, data=None, expected=(200, 201, 202, 204)):
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=4)
        try:
            sent = headers.copy()
            if data is None:
                sent.pop("Content-Type")
            conn.request(method, "/api/" + route, json.dumps(data) if data else None, sent)
            res = conn.getresponse()
            body = res.read()
            if res.status not in expected:
                raise RuntimeError(f"{method} {route} returned {res.status}")
            if not body:
                return None
            return json.loads(body) if "json" in res.getheader("Content-Type", "") else body
        finally:
            conn.close()

    for _ in range(50):
        if server.poll() is not None:
            raise RuntimeError("Server exited")
        try:
            request("GET", "bookmarks", expected=(401, 403))
            break
        except ConnectionRefusedError:
            time.sleep(0.1)
    else:
        raise RuntimeError("Startup timeout")
    print("PASS unauthorized")

    grant = "urn:ietf:params:oauth:grant-type:device_code"
    client = request("POST", "oauth/client", dict(client_name="HarmonyTest", client_uri="https://example.invalid",
                     software_id="org.example.harmonytest", software_version="1.0", grant_types=[grant]))
    device = request("POST", "oauth/device", dict(client_id=client["client_id"], scope="bookmarks:read bookmarks:write profile:read"))
    assert device["device_code"]
    print("PASS OAuth client device")

    cookies = http.cookiejar.CookieJar()
    browser = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPCookieProcessor(cookies))
    login = f"http://127.0.0.1:{port}/login"
    browser.open(login).close()
    form = urllib.parse.urlencode(dict(username="test", password=password)).encode()
    response = browser.open(urllib.request.Request(login, form, {"Referer": login}))
    assert response.url != login
    assert device["verification_uri_complete"].startswith(f"http://127.0.0.1:{port}/")
    page = browser.open(device["verification_uri_complete"])
    page.close()
    approve = urllib.parse.urlencode(dict(granted="1", user_code=device["user_code"])).encode()
    browser.open(urllib.request.Request(page.url, approve, {"Referer": page.url})).close()
    result = request("POST", "oauth/token", dict(grant_type=grant, client_id=client["client_id"],
                                                  device_code=device["device_code"]))
    headers["Authorization"] = "Bearer " + result["access_token"]
    request("GET", "profile")
    assert request("GET", "bookmarks") == []
    print("PASS auth profile empty list")
    request("POST", "bookmarks", dict(url="http://127.0.0.1:%d/" % port, title="Harmony test"))
    items = request("GET", "bookmarks")
    assert len(items) == 1
    path = "bookmarks/" + items[0]["id"]
    for _ in range(50):
        if request("GET", path)["state"] != 2:
            break
        time.sleep(0.1)
    else:
        raise RuntimeError("Bookmark still loading")
    print("PASS creation")
    patch = dict(is_marked=True, is_archived=True, labels=["阅读"], read_progress=100)
    request("PATCH", path, patch)
    updated = request("GET", path)
    for key, value in patch.items():
        assert updated[key] == value, key
    print("PASS favorite archive labels read")
    request("GET", path + "/annotations")
    assert request("GET", "bookmarks?limit=100&offset=100") == []
    assert len(request("GET", "bookmarks?labels=" + urllib.parse.quote("阅读"))) == 1
    request("POST", "bookmarks/collections", dict(name="中文测试", labels="阅读", is_marked=True))
    saved = request("GET", "bookmarks/collections")[0]
    assert saved["name"] == "中文测试" and saved["labels"] == "阅读" and saved["is_marked"]
    print("PASS pagination Chinese labels collection creation")
    request("GET", "bookmarks/sync?since=2026-01-01T00:00:00Z")
    print("PASS annotations collections sync")
    request("DELETE", path)
    print("PASS delete request")
    request("POST", "oauth/revoke", dict(token=result["access_token"]))
    request("GET", "bookmarks", expected=(401, 403))
    print("PASS revoked token rejected")


def main(folder):
    exe = folder / "readeck.exe"
    if len(sys.argv) == 2:
        exe.write_bytes(Path(sys.argv[1]).read_bytes())
    else:
        urllib.request.urlretrieve(URL, exe)
    if hashlib.sha256(exe.read_bytes()).hexdigest() != SHA:
        raise RuntimeError("Unexpected binary")
    env = {k: v for k, v in os.environ.items() if k.upper() in ("SYSTEMROOT", "TEMP", "TMP", "WINDIR")}
    password = secrets.token_urlsafe(32)
    opts = dict(cwd=folder, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run([exe, "migrate"], check=True, env=env, cwd=folder)
    subprocess.run([exe, "user", "-u", "test", "-email", "test@example.invalid", "-p", "env:RD_TEST"],
                   check=True, env=dict(env, RD_TEST=password), **opts)
    with socket.socket() as sock:
        sock.bind(("127.0.0.1", 0))
        port = sock.getsockname()[1]
    server = subprocess.Popen([exe, "serve", "-host", "127.0.0.1", "-port", str(port)], env=env, **opts)
    try:
        test(port, password, server)
    finally:
        server.kill()
        server.wait()


if __name__ == "__main__":
    if not __debug__:
        sys.exit("Assertions must be enabled")
    with tempfile.TemporaryDirectory(prefix="readeck-test-") as temp:
        main(Path(temp))
