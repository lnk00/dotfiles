// WebAuthn for surf, page side (surf-webauthn.diff builds it into surf and runs
// it in every top frame before the page's own scripts). WebKitGTK has no
// WebAuthn, so this gives the page the standard API and passes each request,
// as a string event, to webauthn-bridge.js; surf talks to the security key.
// Signing in with a registered key works; registering a new one does not yet.
(() => {
  'use strict';
  if (window.top !== window || window.PublicKeyCredential) return;

  const b64 = (src) => {
    const u = ArrayBuffer.isView(src)
      ? new Uint8Array(src.buffer, src.byteOffset, src.byteLength)
      : new Uint8Array(src);
    let s = '';
    for (const x of u) s += String.fromCharCode(x);
    return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
  };
  const unb64 = (s) => {
    s = s.replace(/-/g, '+').replace(/_/g, '/');
    while (s.length % 4) s += '=';
    const b = atob(s), u = new Uint8Array(b.length);
    for (let i = 0; i < b.length; i++) u[i] = b.charCodeAt(i);
    return u.buffer;
  };
  const fail = (name, message) => Promise.reject(new DOMException(message, name));
  // what the page asks for, into surf's log ($XDG_RUNTIME_DIR/surf-webauthn.log)
  const log = (text) => document.dispatchEvent(new CustomEvent('surf-webauthn-request',
    { detail: JSON.stringify({ id: 0, op: 'log', text: String(text).slice(0, 300) }) }));

  class AuthenticatorResponse {
    constructor() { throw new TypeError('Illegal constructor'); }
  }
  class AuthenticatorAssertionResponse extends AuthenticatorResponse {}
  class AuthenticatorAttestationResponse extends AuthenticatorResponse {}
  class Credential {
    constructor() { throw new TypeError('Illegal constructor'); }
  }
  const extensions = new WeakMap();
  class PublicKeyCredential extends Credential {
    static isUserVerifyingPlatformAuthenticatorAvailable() {
      log('isUserVerifyingPlatformAuthenticatorAvailable');
      return Promise.resolve(false);
    }
    static isConditionalMediationAvailable() {
      log('isConditionalMediationAvailable');
      return Promise.resolve(false);
    }
    static getClientCapabilities() {
      log('getClientCapabilities');
      return Promise.resolve({
        conditionalCreate: false, conditionalGet: false, hybridTransport: false,
        passkeyPlatformAuthenticator: false, userVerifyingPlatformAuthenticator: false,
        relatedOrigins: false, 'extension:appid': true,
      });
    }
    static parseRequestOptionsFromJSON(o) {
      return Object.assign({}, o, {
        challenge: unb64(o.challenge),
        allowCredentials: (o.allowCredentials || []).map((c) => Object.assign({}, c, { id: unb64(c.id) })),
      });
    }
    getClientExtensionResults() { return Object.assign({}, extensions.get(this)); }
    toJSON() {
      const r = this.response;
      return {
        id: this.id, rawId: this.id, type: this.type,
        authenticatorAttachment: this.authenticatorAttachment,
        response: {
          clientDataJSON: b64(r.clientDataJSON), authenticatorData: b64(r.authenticatorData),
          signature: b64(r.signature), userHandle: r.userHandle ? b64(r.userHandle) : null,
        },
        clientExtensionResults: this.getClientExtensionResults(),
      };
    }
  }

  // requests go out as one event each and come back by id
  let seq = 0;
  const waiting = new Map();
  const send = (req) => document.dispatchEvent(
    new CustomEvent('surf-webauthn-request', { detail: JSON.stringify(req) }));
  document.addEventListener('surf-webauthn-response', (e) => {
    let r;
    try { r = JSON.parse(e.detail); } catch (_) { return; }
    const done = waiting.get(r.id);
    if (done) {
      waiting.delete(r.id);
      done(r);
    }
  });

  const assertion = (r, askedAppid) => {
    const response = Object.create(AuthenticatorAssertionResponse.prototype, {
      clientDataJSON: { value: unb64(r.clientData), enumerable: true },
      authenticatorData: { value: unb64(r.authData), enumerable: true },
      signature: { value: unb64(r.sig), enumerable: true },
      userHandle: { value: r.userHandle ? unb64(r.userHandle) : null, enumerable: true },
    });
    const cred = Object.create(PublicKeyCredential.prototype, {
      id: { value: r.credId, enumerable: true },
      rawId: { value: unb64(r.credId), enumerable: true },
      type: { value: 'public-key', enumerable: true },
      authenticatorAttachment: { value: 'cross-platform', enumerable: true },
      response: { value: response, enumerable: true },
    });
    extensions.set(cred, askedAppid ? { appid: !!r.appid } : {});
    return cred;
  };

  const credentials = {
    get(options = {}) {
      const pk = options.publicKey;
      try {
        log('get: ' + JSON.stringify({ keys: Object.keys(options), mediation: options.mediation,
          rpId: pk && pk.rpId, allow: pk && pk.allowCredentials && pk.allowCredentials.length,
          uv: pk && pk.userVerification, timeout: pk && pk.timeout,
          extensions: pk && pk.extensions && Object.keys(pk.extensions) }));
      } catch (_) { /* logging only */ }
      if (!pk) return fail('NotSupportedError', 'surf only supports security keys');
      if (options.mediation === 'conditional')
        return fail('NotSupportedError', 'surf has no passkey autofill');
      if (options.signal && options.signal.aborted) return fail('AbortError', 'aborted');
      let req;
      try {
        req = {
          id: ++seq, op: 'get', rpId: pk.rpId || '', challenge: b64(pk.challenge),
          allow: (pk.allowCredentials || []).map((c) => b64(c.id)),
          uv: pk.userVerification || 'preferred', timeout: pk.timeout || 60000,
          appid: (pk.extensions && pk.extensions.appid) || '',
        };
      } catch (_) {
        return fail('TypeError', 'bad publicKey options');
      }
      return new Promise((resolve, reject) => {
        waiting.set(req.id, (r) => {
          if (!r.ok) return reject(new DOMException(r.message, r.name));
          try {
            resolve(assertion(r, !!req.appid));
            log('get: signed, handed to the page');
          } catch (err) {
            log('get: bad answer: ' + err);
            reject(new DOMException('surf could not read the key\'s answer', 'NotAllowedError'));
          }
        });
        if (options.signal)
          options.signal.addEventListener('abort', () => {
            if (!waiting.delete(req.id)) return;
            send({ id: req.id, op: 'cancel' });
            reject(new DOMException('aborted', 'AbortError'));
          }, { once: true });
        send(req);
      });
    },
    create(options = {}) {
      log('create: ' + Object.keys(options).join(','));
      return fail('NotSupportedError', 'surf can sign in with a security key but not register one yet');
    },
    store() { return Promise.resolve(undefined); },
    preventSilentAccess() { return Promise.resolve(undefined); },
  };

  // so Object.prototype.toString says [object PublicKeyCredential], as in other browsers
  for (const [name, cls] of Object.entries({ Credential, PublicKeyCredential, AuthenticatorResponse,
    AuthenticatorAssertionResponse, AuthenticatorAttestationResponse }))
    Object.defineProperty(cls.prototype, Symbol.toStringTag, { value: name, configurable: true });
  Object.assign(window, {
    Credential, PublicKeyCredential, AuthenticatorResponse,
    AuthenticatorAssertionResponse, AuthenticatorAttestationResponse,
  });
  Object.defineProperty(Navigator.prototype, 'credentials', {
    get() { return credentials; }, configurable: true, enumerable: true,
  });
  log('ready on ' + location.href.split('?')[0]);
})();
