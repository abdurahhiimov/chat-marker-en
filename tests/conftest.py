"""Shared pieces: a page server, a stand-in for Tampermonkey's storage, a browser."""
import http.server
import json
import os
import sys
import threading
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

PAGES = {
    "/a.html": "<title>Site A</title><p id=p>Alpha private sentence from the first site.</p><p id=q>Second paragraph here.</p>",
    "/b.html": "<title>Site B</title><p id=p>Unrelated text of the other site, long enough to select.</p>",
}


@pytest.fixture(scope="session")
def server():
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            body = PAGES.get(self.path.split("?")[0])
            self.send_response(200 if body else 404)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.end_headers()
            self.wfile.write((body or "").encode())

        def log_message(self, *a):
            pass

    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    yield srv.server_port
    srv.shutdown()


@pytest.fixture(scope="session")
def browser():
    from playwright.sync_api import sync_playwright
    with sync_playwright() as pw:
        b = pw.chromium.launch(executable_path=os.environ.get("CHROME") or None, args=["--no-sandbox"])
        yield b
        b.close()


class Marker:
    """A tab with the marker in it. `storage` plays the script manager's storage and
    is shared between tabs, whatever site they're on."""

    INJECT = """([data, src, lang]) => {
      const attach = Element.prototype.attachShadow;          // the test has to see inside
      Element.prototype.attachShadow = function () { return window.__ui = attach.call(this, { mode: 'open' }); };
      Object.defineProperty(navigator, 'language', { value: lang, configurable: true });
      const store = window.__store = data, listeners = {};
      window.__remote = (k, v) => { store[k] = v; (listeners[k] || []).forEach(f => f(k, null, v, true)); };
      const get = (k, d) => (k in store ? store[k] : d);
      const set = (k, v) => { store[k] = v; window.__save(k, v); };
      new Function('GM_getValue', 'GM_setValue', 'GM_addValueChangeListener', src)(
        get, set, (k, f) => (listeners[k] = listeners[k] || []).push(f));
      Element.prototype.attachShadow = attach;
    }"""

    def __init__(self, browser, url, storage=None, script="chat-marker.user.js", lang="en-US", before=""):
        self.storage = {} if storage is None else storage
        self.errors = []
        self.page = browser.new_context(accept_downloads=True).new_page()
        self.page.on("pageerror", lambda e: self.errors.append(str(e)))
        self.page.expose_function("__save", lambda k, v: self.storage.__setitem__(k, v))
        self.page.goto(url)
        if before:
            self.page.evaluate(before)
        self.page.evaluate(self.INJECT, [dict(self.storage), (ROOT / script).read_text(encoding="utf-8"), lang])
        self.page.wait_for_timeout(300)

    def select(self, js_range):
        self.page.evaluate("() => { const r = document.createRange(), $ = id => document.getElementById(id);" + js_range
                           + "; const s = getSelection(); s.removeAllRanges(); s.addRange(r); }")
        self.page.wait_for_timeout(300)

    def mark(self, start=0, end=22):
        self.select(f"r.setStart($('p').firstChild, {start}); r.setEnd($('p').firstChild, {end})")
        self.page.click("[data-act=plain]")
        self.page.wait_for_timeout(200)

    def ui(self, js):
        return self.page.evaluate("() => { const ui = window.__ui; return " + js + "; }")

    @property
    def db(self):
        return json.loads(self.storage.get("chatmarker.db.v2", '{"highlights": []}'))


@pytest.fixture
def marker(browser, server):
    made = []

    def make(path="/a.html", host="127.0.0.1", **kw):
        m = Marker(browser, f"http://{host}:{server}{path}", **kw)
        made.append(m)
        return m

    yield make
    for m in made:
        m.page.context.close()
        assert not m.errors, m.errors
