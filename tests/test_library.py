import importlib
import json
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor

import pytest
from conftest import ROOT


def hl(i, **kw):
    return {"id": i, "text": f"text {i}", "title": "Page", "url": "https://x.org/a", "tag": "hiring", "color": "#81c784",
            "createdAt": "2026-01-01T10:00:00Z", **kw}


@pytest.fixture(params=["en", "ru"])
def lib(request, tmp_path, monkeypatch):
    monkeypatch.setenv("HOME", str(tmp_path))
    monkeypatch.setenv("CHATMARKER_LANG", request.param)
    for k in ("CHATMARKER_ROOT", "CHATMARKER_HOME", "HIGHLIGHTS_PATH"):
        monkeypatch.delenv(k, raising=False)
    (tmp_path / "Downloads").mkdir()
    import library
    return importlib.reload(library)


def export(tmp_path, *items, name="highlights.json", **extra):
    (tmp_path / "Downloads" / name).write_text(json.dumps({"version": 3, "tags": [], "highlights": items, **extra}))


def test_the_library_is_a_plain_folder_in_home(lib, tmp_path):
    (tmp_path / "Library/CloudStorage/GoogleDrive-me@x.org/My Drive").mkdir(parents=True)
    assert lib.find_root() == tmp_path / "AI Highlights"
    (tmp_path / ".chatmarker").mkdir()
    (tmp_path / ".chatmarker/root.txt").write_text("/somewhere/else\n")
    assert str(lib.find_root()) == "/somewhere/else"


def test_build_makes_everything(lib, tmp_path):
    export(tmp_path, hl("1"), hl("2", tag="", url="https://x.org/r.pdf", page=12), tags=[{"name": "hiring", "color": "#81c784", "doc": True}])
    r = lib.run()
    root = tmp_path / "AI Highlights"
    assert r["items"] == 2 and r["xlsx"] and r["docs"] == ["hiring"]
    names = {p.name for p in root.iterdir()}
    want = {"en": {"Index.md", "Dashboard.html", "Highlights.xlsx", "01 Topics"}, "ru": {"Индекс.md", "Дашборд.html", "Выдержки.xlsx", "01 Темы"}}
    assert want[lib.LANG] <= names
    index = (root / lib.L("Index.md", "Индекс.md")).read_text(encoding="utf-8")
    assert "https://x.org/r.pdf#page=12" in index and lib.L("p. 12", "стр. 12") in index
    for f in root.rglob("*"):
        if f.suffix in (".md", ".html"):
            assert "⟦" not in f.read_text(encoding="utf-8"), f


def test_exports_merge_and_only_a_tombstone_deletes(lib, tmp_path):
    export(tmp_path, hl("1"), hl("2"))
    lib.run()
    export(tmp_path, hl("2", note="new"), hl("3"))          # 1 is missing: evicted, not deleted
    lib.run()
    canon = tmp_path / "AI Highlights/00 Inbox/highlights.json"
    items = {h["id"]: h for h in json.loads(canon.read_text())["highlights"]}
    assert set(items) == {"1", "2", "3"} and items["2"]["note"] == "new"
    export(tmp_path, deleted=["1"])
    lib.run()
    export(tmp_path, hl("1"))                               # a stale export doesn't bring it back
    lib.run()
    assert {h["id"] for h in json.loads(canon.read_text())["highlights"]} == {"2", "3"}


def test_broken_and_evil_exports(lib, tmp_path):
    (tmp_path / "Downloads/highlights-bad.json").write_text("{oops")
    export(tmp_path, hl("1", text="</script><script>window.pwned=1</script>", url="javascript:alert(1)", color="red", page="x"), None, 5)
    assert lib.run()["items"] == 1
    page = (tmp_path / "AI Highlights" / lib.L("Dashboard.html", "Дашборд.html")).read_text(encoding="utf-8")
    assert "</script><script>window.pwned" not in page
    assert lib.fragment_url(hl("1", url="javascript:alert(1)")) == ""


def test_dashboard_and_ask_ai(lib, tmp_path, browser):
    export(tmp_path, hl("1", note="n $& $'"), hl("2", url="https://x.org/r.pdf", page=3))
    lib.run()
    ctx = browser.new_context(permissions=["clipboard-read", "clipboard-write"])
    page = ctx.new_page()
    errors = []
    page.on("pageerror", lambda e: errors.append(str(e)))
    page.goto((tmp_path / "AI Highlights" / lib.L("Dashboard.html", "Дашборд.html")).as_uri())
    assert page.locator(".item").count() == 2
    assert page.locator("#aimenu").is_hidden()
    page.click("#ask")
    page.evaluate("window.__p = ''; navigator.clipboard.writeText = async t => { window.__p = t; }")
    page.click("[data-ai=copy]")
    page.wait_for_timeout(200)
    prompt = page.evaluate("window.__p")
    assert "text 1" in prompt and "https://x.org/r.pdf#page=3" in prompt and "\n1. text" in prompt
    assert "\\n" not in prompt and "Google" not in prompt
    assert not errors
    ctx.close()


@pytest.mark.parametrize("name", ["Highlights Viewer.html", "ru/Просмотр выдержек.html"])
def test_viewer_opens_an_export(name, tmp_path, browser):
    f = tmp_path / "highlights.json"
    f.write_text(json.dumps({"highlights": [hl("1", note="costs $& and $'"), hl("2", url="https://x.org/r.pdf", page=3)]}))
    page = browser.new_page()
    page.goto((ROOT / name).as_uri())
    page.set_input_files("#file", str(f))
    page.wait_for_selector(".item")
    assert page.locator(".item").count() == 2
    assert "costs $& and $'" in page.locator(".note").first.text_content()
    assert page.locator("a[href$='#page=3']").count() == 1
    page.close()


def test_generated_files_are_up_to_date():
    subprocess.run([sys.executable, str(ROOT / "tools/build.py"), "--check"], check=True)


def test_server_answers_over_the_real_protocol(tmp_path):
    pytest.importorskip("mcp")
    import anyio
    from mcp import ClientSession, StdioServerParameters
    from mcp.client.stdio import stdio_client

    (tmp_path / "Downloads").mkdir()
    export(tmp_path, hl("1"), hl("2", color="#ef9a9a", url="https://x.org/r.pdf", page=5))
    params = StdioServerParameters(command=sys.executable, args=[str(ROOT / "scripts/highlights_mcp.py")],
                                   env={"HOME": str(tmp_path), "PATH": "/usr/bin:/bin"})

    async def talk():
        async with stdio_client(params) as (r, w), ClientSession(r, w) as s:
            await s.initialize()
            call = lambda name, **a: s.call_tool(name, a)
            found = (await call("search_highlights", color="красные")).content[0].text
            topics = (await call("list_topics")).content[0].text
            assert "text 2" in found and "text 1" not in found and "#page=5" in found and "p. 5" in found
            assert "#hiring" in topics
            for name in ("list_sources", "stats", "refresh_library", "get_topic_map"):
                res = await call(name)
                assert not res.isError and "Google" not in res.content[0].text, name
            assert not (await call("build_digest", topic="hiring")).isError

    # Playwright keeps its own event loop in the main thread
    with ThreadPoolExecutor(1) as pool:
        pool.submit(anyio.run, talk).result(60)
