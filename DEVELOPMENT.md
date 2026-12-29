# Development

## Map

| File | What it is |
|---|---|
| `chat-marker.user.js` | the marker, both languages |
| `chat-marker-pdf.user.js` | the button and the reader for PDFs |
| `vendor/pdfjs-*.js` | PDF.js and its worker in one file, made from `tools/pdfjs-entry.mjs` |
| `scripts/library.py` | takes exports in, builds the library and the dashboard |
| `scripts/highlights_mcp.py` | the MCP server, a thin layer over `library.py` |
| `src/viewer.html` | the standalone viewer without the dashboard page inside |
| `tools/build.py` | generates the viewers and `ru/chat-marker.user.js` |
| `install.sh` | the installer, both languages (`ru/install.sh` only picks Russian) |

**Don't edit by hand:** `Highlights Viewer.html`, `ru/Просмотр выдержек.html`, `ru/chat-marker.user.js`. Change the source and run `python3 tools/build.py`.

## Two languages, one source

Write both versions where the text is used: `L('English', 'Русский')` in JS, Python and Lua, `t "English" "Русский"` in the installer, `⟦English¦Русский⟧` inside the dashboard and viewer pages.

## Tests

```bash
pip install pytest playwright "mcp[cli]>=1.2,<2" openpyxl python-docx
playwright install chromium
pytest tests
python3 tools/build.py --check
```

`CHROME=/path/to/chrome pytest tests` uses a browser you already have. Script managers have quirks the tests can't see, so try changes in real Tampermonkey too: for example, a regular expression in `@include` installs fine there and then never runs.

## Data

Highlight → Tampermonkey storage → `Downloads/highlights.json` → **merged** into `00 Inbox/highlights.json` → everything else is generated from that.

- A record from a fresh export beats its older version by `id`.
- A record missing from an export stays: it was evicted from the browser's buffer or lives on another computer.
- Only an explicit entry in `deleted` or `deletedTags` deletes. An old export can't bring a deleted record back.
- Changed how the library is built? Raise `BUILD` in `library.py`, or it won't rebuild for people who already have one.

## Things that broke before

- **`localStorage` belongs to the website.** Never write highlights there when the script manager has its own storage.
- **The interface sits in a closed shadow root.** Outside it, events have the host as `target`, and after a delay `event.target` is useless. Read from the element itself.
- **Everything from storage, imports and exports is untrusted.** Text goes through `esc()`, colors through `safeColor()`, addresses must be http, https or file.
- **The CSS Custom Highlight API** can do color, background, underline and shadow. It can't do bold or italic.
- **Tabs share one storage.** Any new write has to survive another tab writing at the same moment, see `watchShared()`.
- **`DASHBOARD_HTML` is JavaScript inside a Python string.** `\n` in JS is written `\\n`, and data goes in through `js()` so that `</script>` can't close the block.
- **The MCP server's stdout belongs to the protocol.** Print through `log()`, it goes to stderr.
- **macOS ships bash 3.2.** No empty arrays under `set -u`, and `${name}` in braces before a non-Latin character.
- **Raising PDF.js:** install the new `pdfjs-dist`, bundle `tools/pdfjs-entry.mjs` with esbuild (`--bundle --format=iife --minify --define:import.meta.url='""'`), put it in `vendor/` under a new name, commit it, then point `@require` at that exact commit with the new sha256.
