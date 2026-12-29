// ==UserScript==
// @name         Chat Marker PDF — highlight inside PDFs
// @name:ru      Chat Marker PDF — выделения в PDF
// @namespace    aziz.chatmarker
// @version      2.0.0
// @description  Adds a button to PDFs in Chrome. Press it and the PDF opens in a reader where Chat Marker works. Page numbers are saved with every highlight.
// @description:ru  Добавляет кнопку на PDF в Chrome. Нажми её, и PDF откроется в читалке, где работает Chat Marker. Номер страницы сохраняется с каждой выдержкой.
// @author       Aziz
// @homepageURL  https://github.com/abdurahhiimov/chat-marker-en
// @supportURL   https://github.com/abdurahhiimov/chat-marker-en/issues
// @updateURL    https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/chat-marker-pdf.user.js
// @downloadURL  https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/main/chat-marker-pdf.user.js
// @match        *://*/*pdf*
// @match        *://*/*PDF*
// @match        file:///*pdf*
// @match        file:///*PDF*
// @require      https://raw.githubusercontent.com/abdurahhiimov/chat-marker-en/2e4fc4c0a33f209c913a493d4b624dfbfddc3746/vendor/pdfjs-6.5.438.js#sha256=40282fc4a77e902af11479a98b0705e3242376b8c0bb4ca79cce68419565fb24
// @grant        GM_xmlhttpRequest
// @connect      self
// @run-at       document-idle
// @noframes
// ==/UserScript==

/*
 * Chrome shows PDFs in its built-in viewer, and scripts aren't allowed in there, so
 * the marker sees nothing. This script draws the same PDF itself with PDF.js, the
 * open library from Mozilla: every page is a picture with an invisible layer of text
 * on top. The marker highlights that text like on any site and takes the page number
 * from data-cm-page. The marker itself knows nothing about PDF files.
 *
 * It's a separate script on purpose: PDF.js is heavy and loads only where the address
 * mentions "pdf", and the marker doesn't need the extra permission to read files.
 *
 * The reader was contributed by a Chat Marker user. See CHANGELOG.md.
 */

(async function () {
  'use strict';

  if (document.contentType !== 'application/pdf') return;

  const lib = globalThis.chatMarkerPdfjs;
  if (!lib) { console.warn('[ChatMarker PDF] PDF.js did not load'); return; }
  const ASSETS = `https://cdn.jsdelivr.net/npm/pdfjs-dist@${lib.version}/`;   // fonts and character maps

  // the marker knows which language was picked; without it we follow the browser
  const lang = () => (document.getElementById('cm-root') || { dataset: {} }).dataset.lang
    || (/^ru\b/i.test(navigator.language || '') ? 'ru' : 'en');
  const L = (en, ru) => (lang() === 'ru' ? ru : en);

  /* ---------------- styles ---------------- */

  const CSS = `
    html, body { margin: 0 !important; padding: 0 !important; height: auto !important;
                 width: auto !important; overflow: hidden !important; background: #3c3f44 !important; }
    #cmpdf-bar { position: fixed; top: 0; left: 0; right: 0; height: 38px; z-index: 2147482000;
                 display: flex; align-items: center; gap: 14px; padding: 0 16px;
                 background: #26282c; color: #e8e8ea; border-bottom: 1px solid #111;
                 font: 13px/1.3 -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;
                 user-select: none; -webkit-user-select: none; }
    #cmpdf-bar b { font-weight: 600; max-width: 45vw; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
    #cmpdf-bar .st { color: #a9abb2; }
    #cmpdf-bar .warn { color: #ffcf6e; }
    #cmpdf-bar a { color: #9ec1ff; text-decoration: none; margin-left: auto; }
    #cmpdf { position: fixed; top: 38px; left: 0; right: 0; bottom: 0; z-index: 2147481000;
             overflow: auto; background: #3c3f44; padding: 26px 0 40px; box-sizing: border-box;
             display: flex; flex-direction: column; align-items: center; gap: 18px; }
    #cmpdf > * { flex: none; }
    body > embed, body > object, body > iframe, embed[type="application/pdf"] { display: none !important; }
    .cmpdf-page { position: relative; background: #fff; box-shadow: 0 1px 6px rgba(0,0,0,.45); }
    .cmpdf-page::before { content: attr(data-cm-page); position: absolute; top: -16px; right: 0;
                          color: #a9abb2; font: 11px -apple-system, sans-serif; user-select: none; }
    .cmpdf-page[data-empty]::after { content: attr(data-empty);
                          position: absolute; top: -16px; left: 0; color: #ffcf6e; font: 11px -apple-system, sans-serif; }
    .cmpdf-page canvas { position: absolute; inset: 0; width: 100%; height: 100%; }
    .cmpdf-pick { margin-top: 80px; padding: 28px 34px; max-width: 520px; background: #fff; border-radius: 10px;
                  font: 15px/1.5 -apple-system, sans-serif; color: #222; text-align: center; }
    .cmpdf-pick button { margin-top: 14px; font-size: 15px; padding: 9px 18px; border-radius: 7px;
                  border: 0; background: #ffd54f; cursor: pointer; }
    .cmpdf-pick.drag { outline: 3px dashed #ffd54f; }

    /* text layer rules from PDF.js's own pdf_viewer.css, trimmed */
    .textLayer { color-scheme: only light; position: absolute; text-align: initial; inset: 0;
                 overflow: clip; line-height: 1; letter-spacing: normal; word-spacing: normal;
                 -webkit-text-size-adjust: none; text-size-adjust: none; forced-color-adjust: none;
                 transform-origin: 0 0; z-index: 2; mix-blend-mode: multiply; --min-font-size: 1;
                 --text-scale-factor: calc(var(--total-scale-factor) * var(--min-font-size));
                 --min-font-size-inv: calc(1 / var(--min-font-size)); }
    .textLayer :is(span, br) { color: transparent; position: absolute; white-space: pre; cursor: text;
                 transform-origin: 0% 0%; user-select: text; -webkit-user-select: text; }
    .textLayer > :not(.markedContent), .textLayer .markedContent span:not(.markedContent) {
                 z-index: 1; --font-height: 0; font-size: calc(var(--text-scale-factor) * var(--font-height));
                 --scale-x: 1; --rotate: 0deg;
                 transform: rotate(var(--rotate)) scaleX(var(--scale-x)) scale(var(--min-font-size-inv)); }
    .textLayer .markedContent { display: contents; }
    .textLayer ::selection { background: rgba(0, 80, 255, .28); }
    .textLayer br::selection { background: transparent; }
    .textLayer .endOfContent { display: block; position: absolute; inset: 100% 0 0; z-index: 0;
                 cursor: default; user-select: none; -webkit-user-select: none; }
    .textLayer.selecting .endOfContent { top: 0; }
  `;

  const el = (tag, props = {}, text) => {
    const e = document.createElement(tag);
    for (const [k, v] of Object.entries(props)) {
      if (k === 'class') e.className = v; else e.setAttribute(k, v);
    }
    if (text != null) e.textContent = text;
    return e;
  };

  function fileName() {
    const raw = location.pathname.split('/').pop() || 'document.pdf';
    try { return decodeURIComponent(raw); } catch { return raw; }
  }

  /* ---------------- getting the file ---------------- */

  /** %PDF- has to be somewhere in the first kilobyte. */
  const looksLikePdf = buf => new TextDecoder('latin1').decode(new Uint8Array(buf, 0, Math.min(1024, buf.byteLength))).includes('%PDF-');

  function gmBytes(url) {
    return new Promise((resolve, reject) => {
      if (typeof GM_xmlhttpRequest !== 'function') return reject(new Error('no GM_xmlhttpRequest'));
      GM_xmlhttpRequest({
        method: 'GET', url, responseType: 'arraybuffer', timeout: 120000,
        onload: r => (r.response && r.response.byteLength) ? resolve(r.response) : reject(new Error('empty answer')),
        onerror: () => reject(new Error('network error')),
        ontimeout: () => reject(new Error('timeout')),
      });
    });
  }

  function xhrBytes(url) {
    return new Promise((resolve, reject) => {
      try {
        const x = new XMLHttpRequest();
        x.open('GET', url, true);
        x.responseType = 'arraybuffer';
        x.onload = () => (x.response && x.response.byteLength) ? resolve(x.response) : reject(new Error('empty'));
        x.onerror = () => reject(new Error('xhr'));
        x.send();
      } catch (e) { reject(e); }
    });
  }

  async function getBytes() {
    if (location.protocol === 'file:') {
      try { return await xhrBytes(location.href); } catch { /* GM_xmlhttpRequest is next */ }
    }
    if (location.protocol !== 'file:') {
      try {
        const r = await fetch(location.href, { credentials: 'include' });
        if (r.ok) {
          const buf = await r.arrayBuffer();
          if (looksLikePdf(buf)) return buf;      // a one-time link answers with a web page the second time
        }
      } catch { /* another way below */ }
    }
    const buf = await gmBytes(location.href);
    if (!looksLikePdf(buf)) throw new Error('not a PDF');
    return buf;
  }

  /* Fallback when Chrome won't let us read the file: pick the same one by hand
     or drop it into the window. */
  function askForFile(host, name) {
    return new Promise(resolve => {
      const box = el('div', { class: 'cmpdf-pick' });
      box.append(
        el('div', {}, L(`Chrome didn't let Chat Marker read “${name}” directly.`, `Chrome не дал Chat Marker прочитать файл «${name}» напрямую.`)),
        el('div', { style: 'color:#666;font-size:13px;margin-top:6px' },
          L('Press the button and pick the same file, or drop it here. Highlights attach to it as usual.',
            'Нажми кнопку и выбери этот же файл или перетащи его сюда. Выделения привяжутся к нему как обычно.')),
      );
      const input = el('input', { type: 'file', accept: 'application/pdf,.pdf', style: 'display:none' });
      const btn = el('button', {}, L('Choose file', 'Выбрать файл'));
      btn.onclick = () => input.click();
      const take = f => { if (f) f.arrayBuffer().then(b => { box.remove(); resolve(b); }); };
      input.onchange = () => take(input.files[0]);
      box.addEventListener('dragover', e => { e.preventDefault(); box.classList.add('drag'); });
      box.addEventListener('dragleave', () => box.classList.remove('drag'));
      box.addEventListener('drop', e => { e.preventDefault(); take(e.dataTransfer.files[0]); });
      window.addEventListener('dragover', e => e.preventDefault());
      window.addEventListener('drop', e => { e.preventDefault(); take(e.dataTransfer && e.dataTransfer.files[0]); });
      box.append(btn, input);
      host.append(box);
    });
  }

  /* ---------------- the button ----------------
     Chrome's own viewer stays the default: forms, printing and signatures live there.
     Our reader opens only when it's asked for. */

  const opener = document.createElement('div');
  opener.style.cssText = 'all: initial; position: fixed; right: 14px; bottom: 134px; z-index: 2147483000;';
  const openBtn = el('button', { type: 'button' }, L('✎ Highlight in this PDF', '✎ Выделять в этом PDF'));
  openBtn.style.cssText = 'all: initial; box-sizing: border-box; height: 38px; padding: 0 16px; border-radius: 19px;'
    + ' background: #ffd54f; color: #2a2205; cursor: pointer; box-shadow: 0 4px 16px rgba(0,0,0,.4);'
    + ' font: 600 13.5px/38px -apple-system, BlinkMacSystemFont, "Segoe UI", sans-serif;';
  opener.append(openBtn);
  document.body.append(opener);
  await new Promise(resolve => openBtn.addEventListener('click', resolve, { once: true }));
  opener.remove();

  /* ---------------- building the reader ---------------- */

  const killNative = () => { for (const e of document.querySelectorAll('embed, object, body > iframe')) e.remove(); };
  killNative();
  // for local files Chrome sometimes inserts its viewer after us
  new MutationObserver(killNative).observe(document.documentElement, { childList: true, subtree: true });
  document.documentElement.removeAttribute('style');
  document.body.removeAttribute('style');
  document.head.append(el('style', {}, CSS));

  const name = fileName();
  document.title = name;

  const bar = el('div', { id: 'cmpdf-bar' });
  const status = el('span', { class: 'st' }, L('Loading…', 'Загружаю…'));
  const warn = el('span', { class: 'warn' });
  const native = el('a', { href: '#', title: L("Back to Chrome's own viewer", 'Вернуться в читалку Chrome') },
    L("Chrome's viewer", 'читалка Chrome'));
  bar.append(el('b', {}, name), status, warn, native);
  const host = el('div', { id: 'cmpdf' });
  document.body.append(bar, host);

  native.onclick = e => {
    e.preventDefault();
    location.reload();
  };
  let bytes;
  try {
    bytes = await getBytes();
  } catch {
    status.textContent = L('One click needed', 'Нужен один клик');
    bytes = await askForFile(host, name);
  }

  status.textContent = L('Opening…', 'Открываю…');
  let doc;
  try {
    doc = await lib.getDocument({
      data: new Uint8Array(bytes),
      cMapUrl: ASSETS + 'cmaps/', cMapPacked: true,
      standardFontDataUrl: ASSETS + 'standard_fonts/',
      wasmUrl: ASSETS + 'wasm/',
    }).promise;
  } catch (e) {
    status.textContent = L("Couldn't open this PDF: ", 'Не удалось открыть PDF: ') + (e && e.message || e);
    return;
  }

  const total = doc.numPages;
  const wantPage = (() => {
    const m = /(?:^|[#&])page=(\d+)/.exec(location.hash);
    return m ? Math.min(total, Math.max(1, +m[1])) : 0;
  })();

  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const targetWidth = () => Math.min(1100, Math.max(480, window.innerWidth - 48));

  /* Page pictures are drawn only near the screen and dropped when far away:
     otherwise a 300-page report eats gigabytes. The text layer is built for all
     pages: the marker needs the whole text to find saved highlights. */
  const pages = new Map();   // number → { wrap, viewport, canvas, busy }

  async function drawCanvas(n) {
    const p = pages.get(n);
    if (!p || p.canvas || p.busy) return;
    p.busy = true;
    try {
      const page = await doc.getPage(n);
      const c = document.createElement('canvas');
      c.width = Math.floor(p.viewport.width * dpr);
      c.height = Math.floor(p.viewport.height * dpr);
      await page.render({
        canvas: c,
        viewport: p.viewport,
        transform: dpr !== 1 ? [dpr, 0, 0, dpr, 0, 0] : null,
      }).promise;
      if (p.wrap.isConnected) { p.wrap.prepend(c); p.canvas = c; }
    } catch (e) {
      console.warn('[ChatMarker PDF] page', n, e);
    } finally {
      p.busy = false;
    }
  }

  function dropCanvas(n) {
    const p = pages.get(n);
    if (!p || !p.canvas) return;
    p.canvas.width = p.canvas.height = 0;
    p.canvas.remove();
    p.canvas = null;
  }

  const near = new IntersectionObserver(entries => {
    for (const e of entries) {
      const n = +e.target.dataset.cmPage;
      if (e.isIntersecting) drawCanvas(n);
    }
  }, { rootMargin: '1200px 0px' });

  const far = new IntersectionObserver(entries => {
    for (const e of entries) {
      if (!e.isIntersecting) dropCanvas(+e.target.dataset.cmPage);
    }
  }, { rootMargin: '4000px 0px' });

  document.addEventListener('mouseup', () => {
    for (const l of document.querySelectorAll('.textLayer.selecting')) l.classList.remove('selecting');
  });

  let empty = 0;
  for (let n = 1; n <= total; n++) {
    const page = await doc.getPage(n);
    const base = page.getViewport({ scale: 1 });
    const viewport = page.getViewport({ scale: targetWidth() / base.width });

    const wrap = el('div', { class: 'cmpdf-page', 'data-cm-page': String(n) });
    wrap.style.width = Math.floor(viewport.width) + 'px';
    wrap.style.height = Math.floor(viewport.height) + 'px';
    const layer = el('div', { class: 'textLayer' });
    layer.style.setProperty('--total-scale-factor', String(viewport.scale * (viewport.userUnit || 1)));
    wrap.append(layer);
    host.append(wrap);
    pages.set(n, { wrap, viewport, canvas: null, busy: false });
    near.observe(wrap);
    far.observe(wrap);

    try {
      const text = await page.getTextContent();
      if (!text.items.some(it => it.str && it.str.trim())) {
        wrap.setAttribute('data-empty', L('scan: no text on this page, nothing to highlight', 'скан: текста на странице нет, выделить нельзя'));
        empty++;
      }
      await new lib.TextLayer({ textContentSource: text, container: layer, viewport }).render();
      // A PDF doesn't store a space at a line break, so words on the seam stick
      // together ("projectReceiving"). Add one at the end of every line and page.
      const lastSpan = el0 => { let p = el0; while (p && p.lastElementChild && p.lastElementChild.tagName === 'SPAN') p = p.lastElementChild; return p; };
      const addSpace = sp => { if (sp && sp.tagName === 'SPAN' && sp.textContent && !/\s$/.test(sp.textContent)) sp.textContent += ' '; };
      for (const br of layer.querySelectorAll('br')) addSpace(lastSpan(br.previousElementSibling));
      addSpace(lastSpan(layer.lastElementChild));
      // smooth selection with no stripes between words, a trick from Mozilla's viewer
      layer.append(el('div', { class: 'endOfContent' }));
      layer.addEventListener('mousedown', () => layer.classList.add('selecting'));
    } catch (e) {
      console.warn('[ChatMarker PDF] text of page', n, e);
    }

    if (n === wantPage) wrap.scrollIntoView({ block: 'start' });
    if (n % 5 === 0 || n === total) {
      status.textContent = n < total
        ? L(`Preparing text: ${n} of ${total}`, `Готовлю текст: ${n} из ${total}`)
        : L(`${total} ${total === 1 ? 'page' : 'pages'}`, `${total} стр.`);
    }
    if (empty) {
      warn.textContent = empty === total
        ? L("This is a scan: there's no text to highlight", 'Это скан: текста нет, выделять нельзя')
        : L(`Scanned pages without text: ${empty}`, `Сканов без текста: ${empty} стр.`);
    }
    // let the browser breathe between pages
    if (n % 10 === 0) await new Promise(r => setTimeout(r, 0));
  }

  if (wantPage) {
    const p = pages.get(wantPage);
    if (p) p.wrap.scrollIntoView({ block: 'start' });
  }
})();
