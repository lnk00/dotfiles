// WebAuthn for surf, the relay (surf-webauthn.diff builds it into surf and runs
// it in every top frame, in the "webauthn" script world, where the page can't
// reach it). It takes webauthn-page.js's requests, adds the page's real origin
// (location here can't be faked by the page) and hands them to surf, which
// checks them and talks to the security key. Frames from other sites have their
// own document, so they can't send requests here.
(() => {
  'use strict';
  if (window.top !== window || window.surfWebauthn) return;
  window.surfWebauthn = true;

  const surf = window.webkit.messageHandlers.webauthn;
  const answer = (id, r) => document.dispatchEvent(new CustomEvent('surf-webauthn-response',
    { detail: JSON.stringify(Object.assign(r, { id })) }));

  document.addEventListener('surf-webauthn-request', async (e) => {
    let q;
    try { q = JSON.parse(e.detail); } catch (_) { return; }
    if (!q || typeof q !== 'object' || typeof q.id !== 'number') return;
    const msg = {
      op: String(q.op), origin: location.origin, rpId: String(q.rpId || ''),
      challenge: String(q.challenge || ''), uv: String(q.uv || ''),
      appid: String(q.appid || ''), timeout: Number(q.timeout) || 60000,
      allow: Array.isArray(q.allow) ? q.allow.map(String) : [],
      text: String(q.text || '').slice(0, 300),
    };
    let r;
    try {
      r = JSON.parse(await surf.postMessage(msg));
    } catch (err) {
      r = { ok: false, name: 'NotAllowedError', message: String(err) };
    }
    if (msg.op !== 'cancel' && msg.op !== 'log') answer(q.id, r);
  });
})();
