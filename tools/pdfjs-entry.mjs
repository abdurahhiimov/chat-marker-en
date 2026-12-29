// Bundles PDF.js and its worker into one classic script, because Tampermonkey's
// @require can't load ES modules. The worker runs on the main thread through
// globalThis.pdfjsWorker, so there's no worker address for a site's CSP to block.
import * as worker from 'pdfjs-dist/legacy/build/pdf.worker.mjs';
import * as lib from 'pdfjs-dist/legacy/build/pdf.mjs';

globalThis.pdfjsWorker = worker;
globalThis.chatMarkerPdfjs = lib;
