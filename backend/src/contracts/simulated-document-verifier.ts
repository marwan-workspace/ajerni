import { createHash } from 'node:crypto';

const script = `
'use strict';
const form = document.querySelector('form');
const field = document.querySelector('#document');
const result = document.querySelector('#result');
let attempt = 0;
field.addEventListener?.('change', () => { ++attempt; result.textContent = ''; });
form.addEventListener('submit', async (event) => {
  event.preventDefault();
  const current = ++attempt;
  const file = field.files[0];
  if (!file || file.size > 1048576) {
    result.textContent = 'Choose the issued PDF (up to 1 MB).';
    return;
  }
  if (!globalThis.crypto?.subtle) {
    result.textContent = 'Use HTTPS or open the verifier on the local computer. استخدم اتصالاً آمناً أو افتح الصفحة على جهاز العرض.';
    return;
  }
  try {
    const hash = await crypto.subtle.digest('SHA-256', await file.arrayBuffer());
    if (current !== attempt) return;
    const actual = Array.from(new Uint8Array(hash), (value) => value.toString(16).padStart(2, '0')).join('');
    result.textContent = actual === form.dataset.digest
      ? 'Match. This file is the issued Ajerni PDF. الملف مطابق.'
      : 'No match. This file differs from the issued PDF. الملف غير مطابق.';
  } catch {
    if (current === attempt) result.textContent = 'This browser could not check the file.';
  }
});
`;

export const simulatedVerifierCsp =
  "default-src 'none'; frame-ancestors 'none'; form-action 'none'; base-uri 'none'; style-src 'unsafe-inline'; script-src 'sha256-" +
  createHash('sha256').update(script).digest('base64') +
  "'";

export function renderSimulatedDocumentVerifier(digest: string) {
  if (!/^[0-9a-f]{64}$/.test(digest))
    throw new Error('Unexpected document digest');
  return `<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Verify an Ajerni agreement</title>
<style>body{max-width:40rem;margin:3rem auto;padding:0 1.25rem;font:1rem/1.55 system-ui;color:#18342b}
code{overflow-wrap:anywhere}form{display:grid;gap:1rem}button{width:fit-content;padding:.5rem .9rem}</style>
<main><h1>Verify an Ajerni agreement</h1>
<p>Choose the PDF to compare its exact bytes with the issued copy. This agreement is not legally binding. Your file stays on this device.</p>
<p lang="ar" dir="rtl">اختر نسخة العقد للتحقق من مطابقتها. العقد غير ملزم قانونيًا. يبقى الملف على جهازك.</p>
<p>Issued PDF SHA-256 <code>${digest}</code></p>
<form data-digest="${digest}"><label for="document">PDF</label>
<input id="document" type="file" accept="application/pdf,.pdf" required>
<button type="submit">Check file / تحقق من الملف</button></form>
<p id="result" role="status"></p></main>
<script>${script}</script></html>`;
}
