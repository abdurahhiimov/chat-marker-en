# Chat Marker

**English** · [Русский](ru/README.md)

A highlighter for the browser. Mark something in a chat with an AI or in an article, and it stays marked when you come back, sorted by topic, in a library you can later just ask questions about.

Ordinary bookmarks save a whole page. This saves the actual thought, with your note on it, a topic, and a link to the exact spot where it was said.

![The selection popup](docs/img/2-popup.jpg)

## What it actually does

Select text with the mouse and a popup shows up with colors. Pick one, add a note and a topic if you feel like it, keep reading.

The highlight lives on the page. Close the tab, come back a week later, it's still there. Works anywhere: claude.ai, ChatGPT, documentation, news, any site with text on it.

There's a side panel with everything you've collected: search, filters by topic, jump to any highlight in one click.

![The side panel](docs/img/3-panel.jpg)

After that it's three levels, and each one past the first is optional.

## Level 1. Browser only

Five minutes, no terminal at all. You get the marker and a viewer for your highlights.

**Step 1. Install Tampermonkey**, the extension that lets the browser run user scripts. [tampermonkey.net](https://www.tampermonkey.net) → the Chrome button → Install → Add extension.

**Step 2. Let it run scripts.** This is a separate step, nothing works without it, and Chrome won't explain why.

Right-click the Tampermonkey icon → Manage extension → turn on **Allow User Scripts**.

No such switch? Your Chrome is older. Then: `chrome://extensions` → top right corner → **Developer mode**.

**Step 3. Install the script itself.** Open [this link](https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/chat-marker.user.js) and Tampermonkey will catch it and show an Install button. Press it.

**Step 4.** Open any article and reload the page (Cmd+R). A round button appears in the bottom right. Select some text and you'll see the color popup.

**Step 5, for PDFs.** Install [the second script](https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/chat-marker-pdf.user.js) the same way. PDFs in Chrome get a yellow button, **Highlight in this PDF**. Press it and the PDF opens in a reader where the marker works, and every highlight remembers its page number.

**Step 6, for reading your highlights back.** Download [Highlights Viewer.html](https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/Highlights%20Viewer.html) (right click → Save link as). Open the file by double-clicking it and drag in `highlights.json`, the one the panel saves with **Export to library**.

![The viewer](docs/img/viewer-loaded.jpg)

Search, filters by topic, a jump back to the original, and a markdown export. The file is self-contained: it needs no internet, sends nothing anywhere, and does all its work inside the browser.

This is enough for a long time. The rest is for when you want it all filed away on its own.

## Level 2. A library that builds itself

One command in the terminal. Python, programming: none of it needs to be there beforehand, the installer sorts it out.

Open Terminal (Cmd+Space, type "Terminal"), paste this and hit Enter:

```bash
curl -fsSL https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/install.sh | bash
```

It won't ask for an admin password. Nothing touches the system: it all lives in two folders and both come off with one command.

If there's no Python on the Mac, the installer downloads its own, just for itself. The library is an ordinary folder, `AI Highlights` in your home folder. Want it somewhere else? Put the path in front: `curl … | CHATMARKER_ROOT="/your/folder" bash`.

What you end up with: a folder where exports arrive on their own and get filed by topic, by page and by date. Plus an index, a spreadsheet and the same dashboard, built for you this time.

```
AI Highlights/
├── 00 Inbox/         raw material
├── 01 Topics/        hiring.md, unit economics.md
├── 02 Pages/         by source
├── 04 Drafts/        your territory, the script stays out
├── 06 Documents/     a live .docx per topic you've flagged
├── Index.md          start here
├── Highlights.xlsx
└── Dashboard.html
```

Exports **merge**, they don't overwrite. You can export from two computers and lose nothing. Deleting a highlight in the browser deletes it from the library too, but a highlight pushed out of the browser's buffer stays: the library is the archive.

## Level 3. Ask any AI

**With any AI, nothing to connect.** Open `Dashboard.html`, pick a topic and press **Ask AI to sort it out**. Choose Claude, ChatGPT or Gemini, or just copy the prompt. Your highlights, notes and source links go into the prompt, you paste it into the chat. From the side panel it's even shorter: **Into the input** drops the filtered highlights into the chat you have open.

**With a connection, the AI searches the library itself.** The installer hooks up Claude Desktop if it's there. For any other app that can start a local MCP server, the settings are in `~/.chatmarker/mcp.json`. After that you don't have to go looking:

> what have I collected on hiring

> pull all the green highlights about unit economics into a summary

> show me the red ones, that's the stuff I meant to come back to

It searches by topic, color, source and date. After installing, restart Claude Desktop with **Cmd+Q**. Just closing the window isn't enough.

## Capture outside the browser: Word, PowerPoint, Preview

PDFs open in the browser, see step 5 above. For everything else there's a small add-on, [Hammerspoon](https://www.hammerspoon.org): one hotkey saves the selected text from any app.

Install Hammerspoon (Download, then drag it to Applications) and run `bash ~/.chatmarker/update.sh`. The config writes itself. After that, in any app: select text → `⌃⌥⌘1…4` → the highlight is in your library, tagged with which app and window it came from. It saves the text, it doesn't paint anything inside the document.

| Hotkey | What it does |
|---|---|
| `⌃⌥⌘1` | wording (yellow) |
| `⌃⌥⌘2` | idea (green) |
| `⌃⌥⌘3` | fact or method (blue) |
| `⌃⌥⌘4` | debatable, come back to it (red) |
| `⌃⌥⌘N` | capture and write a note with a topic right away |
| `⌃⌥⌘O` | open the library folder |

From Preview, a highlight also remembers the PDF page number.

Why three modifier keys instead of Alt plus a digit: Alt+1…4 is already taken by the browser marker. Shorten it and the browser side breaks, quietly.

The first time you run it, Hammerspoon asks for Accessibility permission. Without it the hotkeys do nothing. That's normal, grant it once.

## Living with it

You mark things as you read, without stopping. The script exports on its own every ten minutes when there's something to send, or right away with **Export to library** in the panel. From there you either drop the file into the viewer or, on level 2, it makes its own way into the library.

**When does the library refresh?** While your AI app is open, every ten minutes and before every question. Without one, double-click **Refresh library** in the Documents/Chat Marker folder.

The export has to land in the Downloads folder itself or one level down (`Downloads/Highlights`, say). The automation doesn't look any deeper.

Hotkeys: `Alt+1…9` puts the selection into one of your recent topics, `Alt+H` opens the side panel.

Topics: press **＋** in the popup and type a name. In the panel, topics become filters, and the last two sit right in the popup.

**English or Russian:** the button is at the bottom of the side panel.

![Topics](docs/img/4-tags.jpg)

## Where the data goes

Nowhere. Highlights sit in Tampermonkey's storage inside your browser, the export lands in Downloads, the library is a folder on your disk. This thing has no server, no account and no signup.

Websites can't read your highlights. They're kept out of the page's own storage, and the panel is closed off from the page. (Versions up to 1.2.1 got this wrong, see the [changelog](CHANGELOG.md).)

If you ask an AI, the highlights you send go to that AI, and only then.

The PDF reader takes fonts from a public CDN (jsDelivr) when a PDF doesn't carry its own. The PDF itself isn't sent anywhere.

## If something isn't working

**No button showed up.** The tab wasn't reloaded after installing the script. If it's still empty after Cmd+R, then Allow User Scripts (step 2) is almost certainly off.

**A highlight disappeared after a reload.** The text on the page changed, which happens on sites with a lot of movement. The highlight isn't lost, it's in the panel and in the export, it just couldn't be painted onto the new text.

**No yellow button on a PDF.** It shows up when the address contains "pdf". For files on your disk, also turn on **Allow access to file URLs** for Tampermonkey (right-click the icon → Manage extension).

**A local PDF asks me to pick the file.** That's Tampermonkey's default. Pick it once and carry on, or open Tampermonkey's Settings → Config mode **Advanced** → Security → allow scripts to access **all local files**.

**The PDF is a scan.** There's no text in it, so there's nothing to highlight. The reader says so.

**The library isn't updating, or the AI doesn't see it.** This shows what's in the way:

```bash
~/.chatmarker/venv/bin/python ~/.chatmarker/library.py --check
```

## Update and remove

```bash
bash ~/.chatmarker/update.sh      # get the current version
bash ~/.chatmarker/uninstall.sh   # remove everything it installed
```

If you've edited the installed files by hand, the update notices, makes a copy and asks before replacing them. The browser scripts update through Tampermonkey. If you've changed those yourself, turn off updates for them in Tampermonkey, or the next version will replace yours.

Removing doesn't touch the library of highlights or the Documents/Chat Marker folder. The scripts come out of Tampermonkey by hand, from the extension's dashboard.

## What's inside

| | |
|---|---|
| `chat-marker.user.js` | the marker itself, both languages |
| `chat-marker-pdf.user.js` | the button and the reader for PDFs |
| `Highlights Viewer.html` | the standalone viewer, works with nothing else installed |
| `install.sh` | the installer for levels 2 and 3 |
| `scripts/library.py` | the library builder |
| `scripts/highlights_mcp.py` | the bridge to AI apps |
| `docs/Chat Marker — manual.html` | the full manual with screenshots |
| `ru/` | the Russian docs, and what the Russian edition needs to keep updating |
| `tests/`, `DEVELOPMENT.md` | for those who want to change something |

The step-by-step version for anyone who's seen a terminal twice is in [INSTALL.md](INSTALL.md).

## Requirements

macOS for levels 2 and 3. Level 1 runs on any system and any Chromium browser with Tampermonkey: Chrome, Arc, Edge, Brave, Vivaldi. On Safari, see [docs/Safari.md](docs/Safari.md).

## License

MIT. Do what you like.

## Copyright & provenance

Copyright (c) 2026 Aziz Abdurahimov. Licensed under MIT (see [LICENSE](LICENSE)) — you can use, copy, modify, and redistribute this, including commercially, as long as the license text stays attached.

Being MIT and public doesn't mean it's unowned. The code is still copyrighted; the license is what grants everyone permission to use it, not a waiver of authorship. This repo's commit history (under this GitHub account, with timestamps going back to the first commit) is the record of who wrote it and when, same as it would be for any other project.

If you build on this, a link back or a mention is appreciated but not legally required under MIT — the license only requires keeping the copyright notice in copies of the code itself.

This section is general information, not legal advice — I'm not a lawyer. If you're dealing with an actual dispute over this code, a lawyer familiar with IP/copyright in your jurisdiction is who you want, not a README.
