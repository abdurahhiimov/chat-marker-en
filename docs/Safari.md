# Safari

It works in Safari 17.2 and newer, with one difference: the script manager.

**Tampermonkey for Safari** (paid, in the App Store) behaves the same as in Chrome. Install both scripts by their links from the [README](../README.md).

**Userscripts** (free, open source, in the App Store) takes scripts from a folder:

1. Safari → Settings → Extensions → turn on Userscripts and allow it on every website.
2. Click its icon in the toolbar and pick a folder for scripts.
3. Put `chat-marker.user.js` in that folder and reload the page.

Things to know:

- On the first export Safari asks whether to allow downloads from the site. Allow it, otherwise the export silently does nothing.
- If the button doesn't show up, check that the extension is allowed on this particular site. By default Safari gives permission for one site or one day.
- Every browser keeps its own highlights. Export from both, and the library merges them without duplicates.
- PDFs were tested only in Chrome.
