import json


def test_highlight_is_saved_and_painted(marker):
    m = marker()
    m.mark()
    h = m.db["highlights"][0]
    assert h["text"] == "Alpha private sentence"
    assert "page" not in h                       # only PDFs have pages
    assert m.page.evaluate("[...CSS.highlights.keys()].length") == 1


def test_highlight_survives_a_reload(marker):
    m = marker()
    m.mark()
    again = marker(storage=m.storage)
    assert again.page.evaluate("[...CSS.highlights.keys()].length") == 1


def test_popup_shows_when_the_selection_ends_between_words(marker):
    """The edge of a selection can be an element, not text. Up to 1.2.1 nothing showed."""
    m = marker()
    m.select("r.setStart($('p').firstChild, 0); r.setEnd(document.body, 2)")
    assert m.ui("!!ui.querySelector('.cm-pop')")


# ---------------------------------------------------------------- privacy

KEYS = "Object.keys(localStorage).filter(k => k.startsWith('chatmarker'))"


def test_nothing_is_left_in_the_sites_storage(marker):
    a = marker()
    a.mark()
    b = marker("/b.html", host="localhost", storage=a.storage)
    b.mark(0, 14)
    b.page.evaluate("window.dispatchEvent(new Event('focus'))")
    b.page.wait_for_timeout(400)
    assert len(b.db["highlights"]) == 2
    assert a.page.evaluate(KEYS) == b.page.evaluate(KEYS) == []


def test_a_change_from_another_tab_does_not_leak_either(marker):
    a = marker()
    a.mark()
    b = marker("/b.html", host="localhost")
    b.page.evaluate("v => window.__remote('chatmarker.db.v2', v)", a.storage["chatmarker.db.v2"])
    b.page.wait_for_timeout(300)
    assert b.ui("ui.querySelector('.cm-fab b').textContent") == "1"      # it did arrive
    assert b.page.evaluate(KEYS) == []


def test_copies_from_old_versions_are_wiped(marker):
    a = marker()
    a.mark()
    b = marker("/b.html", host="localhost", storage=a.storage,
               before="for (const k of ['db', 'tags', 'settings']) localStorage.setItem(`chatmarker.${k}.v2`, '{}')")
    assert b.page.evaluate(KEYS) == []


def test_a_base_that_exists_only_on_the_page_is_rescued_first(marker):
    old = json.dumps({"highlights": [{"id": "x1", "conv": "127.0.0.1::/a.html", "text": "Alpha", "color": "#ffd54f",
                                      "fmt": [], "anchor": {"exact": "Alpha"}, "createdAt": "2026-01-01T00:00:00Z"}]})
    m = marker(before=f"localStorage.setItem('chatmarker.db.v2', {json.dumps(old)})")
    assert [h["id"] for h in m.db["highlights"]] == ["x1"]
    assert m.page.evaluate(KEYS) == []


def test_the_page_cannot_read_the_panel(marker):
    m = marker()
    m.mark()
    m.page.keyboard.press("Alt+KeyH")
    assert "Alpha private sentence" in m.ui("ui.querySelector('.cm-panel').textContent")
    b = m.page.evaluate("() => { const h = document.getElementById('cm-root'); return [h.childNodes.length, h.textContent]; }")
    assert b == [0, ""]
    src = open(__file__.replace("tests/test_marker.py", "chat-marker.user.js"), encoding="utf-8").read()
    assert "attachShadow({ mode: 'closed' })" in src


def test_html_in_imported_data_stays_text(marker):
    evil = {"highlights": [{"id": "\"><img src=x onerror=window.pwned=1>", "conv": "127.0.0.1::/a.html", "text": "<img src=x onerror=window.pwned=1>",
                            "title": "<b>t</b>", "tag": "<i>x</i>", "color": "red;}*{display:none", "fmt": [],
                            "url": "javascript:window.pwned=1", "page": "<b>", "anchor": {"exact": "Alpha"}, "createdAt": "2026-01-01"}]}
    m = marker(storage={"chatmarker.db.v2": json.dumps(evil), "chatmarker.tags.v2": '{"list": []}'})
    m.page.keyboard.press("Alt+KeyH")
    m.page.wait_for_timeout(300)
    assert m.page.evaluate("window.pwned") is None
    assert m.ui("ui.querySelectorAll('.cm-list img, .cm-list b, .cm-list i').length") == 0
    assert m.ui("ui.querySelector('.cm-list a').getAttribute('href')") == ""


# ---------------------------------------------------------------- language

def test_language_follows_the_browser_and_the_switch(marker):
    m = marker(lang="ru-RU")
    m.page.keyboard.press("Alt+KeyH")
    assert "Выдержки" in m.ui("ui.querySelector('h2').textContent")
    m.page.click("[data-act=lang]")
    assert "Highlights" in m.ui("ui.querySelector('h2').textContent")
    assert json.loads(m.storage["chatmarker.settings.v2"])["lang"] == "en"
    again = marker(storage=m.storage, lang="ru-RU")
    assert again.ui("ui.querySelector('.cm-fab').title") == "Highlights (Alt+H)"


def test_old_russian_edition_starts_in_russian(marker):
    m = marker(script="ru/chat-marker.user.js", lang="en-US")
    assert m.ui("ui.querySelector('.cm-fab').title") == "Выдержки (Alt+H)"


# ---------------------------------------------------------------- everyday things

def test_topic_note_delete_and_export(marker):
    m = marker()
    m.select("r.setStart($('p').firstChild, 0); r.setEnd($('p').firstChild, 5)")
    m.page.click("[data-act=new]")
    m.page.fill("[data-role=tagname]", "hiring")
    m.page.click("[data-act=create]")
    m.page.wait_for_timeout(200)
    assert m.db["highlights"][0]["tag"] == "hiring"

    m.page.keyboard.press("Alt+KeyH")
    with m.page.expect_download() as d:
        m.page.click(".cm-actions [data-act=dl-json]")
    out = json.loads(open(d.value.path(), encoding="utf-8").read())
    assert out["version"] == 3 and out["highlights"][0]["text"] == "Alpha"

    hid = m.db["highlights"][0]["id"]
    m.page.click(f"[data-del='{hid}']")
    assert m.db["highlights"] == [] and hid in m.db["deleted"]


def test_typing_in_the_search_keeps_the_focus(marker):
    m = marker()
    m.mark()
    m.page.keyboard.press("Alt+KeyH")
    m.page.click("[data-role=q]")
    m.page.keyboard.type("alpha", delay=60)
    m.page.wait_for_timeout(300)
    assert m.ui("ui.activeElement && ui.activeElement.value") == "alpha"
    assert m.ui("ui.querySelectorAll('.cm-item').length") == 1


def test_pdf_page_makes_the_link(marker):
    db = {"highlights": [{"id": "p", "conv": "x::/r.pdf", "url": "https://x.org/r.pdf#old", "title": "r.pdf", "text": "t", "color": "#ffd54f",
                          "fmt": [], "page": 7, "anchor": {"exact": "t"}, "createdAt": "2026-01-01T00:00:00Z"}]}
    m = marker(storage={"chatmarker.db.v2": json.dumps(db), "chatmarker.tags.v2": '{"list": []}'})
    m.page.keyboard.press("Alt+KeyH")
    assert m.ui("ui.querySelector('.cm-list a').getAttribute('href')") == "https://x.org/r.pdf#page=7"
    assert "p. 7" in m.ui("ui.querySelector('.cm-item').textContent")
