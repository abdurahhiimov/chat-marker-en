# Changelog

## 2.0.0

**Privacy fix, please update.** Up to 1.2.1 the script kept a copy of all your highlights in the storage of every website where you marked something or switched back to an open tab. That site's own code could read the copy: the texts, your notes and the addresses they came from. Now nothing goes there, and the copies left by old versions are wiped the next time you open those sites. The side panel is also closed off from the page.

New:

- **PDFs.** A button in Chrome opens a PDF in a reader where the marker works, for files from the web and from your disk. Page numbers are saved and shown everywhere, and links open the PDF on the right page. The reader was contributed by a Chat Marker user.
- **Any AI.** "Ask AI to sort it out" in the dashboard and the viewer prepares a prompt with your highlights for Claude, ChatGPT, Gemini or any other chat. The library server isn't tied to Claude Desktop: settings for other apps are in `~/.chatmarker/mcp.json`.
- **One script for both languages**, with a switch in the side panel.
- `library.py --check` shows why something isn't working.

Changed:

- **No Google Drive.** The library is a folder on your disk, `~/AI Highlights` by default. If yours was in Google Drive, it stays there untouched, and the installer prints the command to go on using it. Any other folder you picked stays as it is.
- **No background helper and no Full Disk Access.** macOS didn't let the helper into Downloads and cloud folders, so for many people it never worked. The library now refreshes while your AI app is open, or when you double-click "Refresh library". Updating removes the old helper.
- Updating asks before replacing files you edited by hand, and keeps a copy.
- The installer no longer replaces Claude's settings file if it can't read it.

Fixed:

- The popup silently didn't appear when a selection ended between words or paragraphs (reported and fixed by the same contributor).
- The viewer garbled highlights containing `$&` or `$'`.
- Text in the popup was hard to read on white pages.

## 1.2.1 and earlier

See the commit history.
