#!/usr/bin/env python3
"""Generates the files that exist in two languages from one source.

    python3 tools/build.py            # write
    python3 tools/build.py --check    # fail if something is out of date (CI)

  src/viewer.html + the dashboard page in scripts/library.py
        → Highlights Viewer.html, ru/Просмотр выдержек.html
  chat-marker.user.js
        → ru/chat-marker.user.js, for those who installed the Russian edition before
          2.0: the same script under its old name and update address.
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import library  # noqa: E402


def viewer(lang: str) -> str:
    library.LANG = lang
    page = library._icons(library.DASHBOARD_HTML).replace("</script>", "<\\/script>")
    shell = (ROOT / "src/viewer.html").read_text(encoding="utf-8")
    return library.localize(shell.replace("__TEMPLATE__", page))


def russian_script() -> str:
    s = (ROOT / "chat-marker.user.js").read_text(encoding="utf-8")
    for pattern, new in (
        (r"// @name  .*", "// @name         Chat Marker — маркер и заметки на любой странице"),
        (r"// @name:ru.*\n", ""),
        (r"// @description  .*", "// @description  Выделяй текст маркером на любом сайте, вешай тему и стиль, ищи по всей базе, выгружай в библиотеку."),
        (r"// @description:ru.*\n", ""),
        (r"(// @(?:update|download)URL .*/main/)chat-marker\.user\.js", r"\1ru/chat-marker.user.js"),
        (r"const DEFAULT_LANG = '';", "const DEFAULT_LANG = 'ru';"),
    ):
        s, n = re.subn(pattern, new, s)
        assert n, pattern
    return s


OUTPUTS = {
    "Highlights Viewer.html": lambda: viewer("en"),
    "ru/Просмотр выдержек.html": lambda: viewer("ru"),
    "ru/chat-marker.user.js": russian_script,
}

if __name__ == "__main__":
    stale = []
    for name, make in OUTPUTS.items():
        path, text = ROOT / name, make()
        if path.exists() and path.read_text(encoding="utf-8") == text:
            continue
        stale.append(name)
        if "--check" not in sys.argv:
            path.write_text(text, encoding="utf-8")
            print("written:", name)
    if "--check" in sys.argv and stale:
        sys.exit("out of date, run tools/build.py: " + ", ".join(stale))
