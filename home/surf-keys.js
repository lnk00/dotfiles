// Tridactyl's default normal-mode keys for surf. surf runs this in its own script
// world (suckless/surf/surf-keyscript.diff): the page can't see it, and post()
// asks surf for what a page can't do (tabs, clipboard, find).
//
//   j k h l  C-d C-u  gg G ^ $   scroll        f F ;y  hint: follow, new tab, copy
//   H L  r R x                   back, forward, reload, hard reload, stop
//   o O t T s S                  open (O, T: from this URL), search; in a new tab
//   yy p P                       copy URL, open the clipboard (P: in a new tab)
//   d u  J K gT gt               close tab, reopen it, previous / next tab
//   / n N                        find, next, previous
//   gi gu gU ]] [[               first input, up, root, next / previous page
//   Escape                       leave a text field, cancel; Shift+Escape: ignore mode
(() => {
  'use strict';
  // surf also runs this by hand on about:blank, where WebKit injects no user script;
  // once per page either way (window is this script world's own)
  if (window.top !== window || window.surfKeys) return;
  window.surfKeys = true;

  const post = (msg) => window.webkit.messageHandlers.surf.postMessage(msg);
  const HINTCHARS = 'hjklasdfgyuiopqwertnmzxcvb';
  const LINE = 200; // j/k, like Tridactyl's "scrollline 10"
  const COLUMN = 50; // h/l, "scrollpx 50"

  // the bar, hints and ignore badge live in a closed shadow root: page CSS can't
  // reach them, and page scripts can't reach them either
  const host = document.createElement('surf-keys');
  const ui = host.attachShadow({ mode: 'closed' });
  ui.innerHTML = `<style>
    :host { all: initial; }
    * { font: 12px monospace; color: #000; box-sizing: border-box; }
    .hint { position: fixed; z-index: 2147483647; padding: 0 2px; font-weight: bold;
            background: #000; color: #fff; line-height: 14px; text-transform: none; }
    .hint b { color: #000; background: #fff; font-weight: bold; }
    #bar { position: fixed; z-index: 2147483647; left: 0; right: 0; bottom: 0;
           display: flex; padding: 2px 4px; background: #fff; border-top: 1px solid #000; }
    #bar input { flex: 1; border: 0; outline: 0; padding: 0 0 0 1ch; background: #fff; }
    #badge { position: fixed; z-index: 2147483647; right: 0; bottom: 0; padding: 0 4px;
             background: #000; color: #fff; }
    [hidden] { display: none !important; }
  </style>
  <div id="hints"></div>
  <div id="bar" hidden><span id="prompt"></span><input id="input"></div>
  <div id="badge" hidden>-- IGNORE --</div>`;
  const $ = (id) => ui.getElementById(id);
  const mount = () => {
    if (!host.isConnected) document.documentElement.appendChild(host);
  };

  // ---- focus ------------------------------------------------------------------

  const active = () => {
    let a = document.activeElement;
    while (a && a.shadowRoot && a.shadowRoot.activeElement) a = a.shadowRoot.activeElement;
    return a;
  };
  const NOTEXT = ['button', 'checkbox', 'color', 'file', 'hidden', 'image', 'radio',
                  'range', 'reset', 'submit'];
  const editable = (el) => !!el && (el.isContentEditable ||
    el.tagName === 'TEXTAREA' || el.tagName === 'SELECT' ||
    (el.tagName === 'INPUT' && !NOTEXT.includes((el.type || 'text').toLowerCase())));
  const visible = (el) => {
    const r = el.getClientRects()[0];
    if (!r || r.width < 1 || r.height < 1) return false;
    if (r.bottom < 0 || r.right < 0 || r.top > innerHeight || r.left > innerWidth) return false;
    const s = getComputedStyle(el);
    return s.visibility !== 'hidden' && s.opacity !== '0';
  };

  // ---- scrolling --------------------------------------------------------------

  // the page if it scrolls, else its biggest scrolling box (Gmail, Slack, ...)
  let scroller = null, scrollerAt = 0;
  const findScroller = () => {
    const se = document.scrollingElement || document.documentElement;
    if (se.scrollHeight > se.clientHeight + 1) return se;
    let best = se, area = 0;
    for (const el of document.querySelectorAll('*')) {
      if (el.scrollHeight <= el.clientHeight + 1) continue;
      const o = getComputedStyle(el).overflowY;
      if (o !== 'auto' && o !== 'scroll') continue;
      const r = el.getBoundingClientRect();
      if (r.width * r.height > area && visible(el)) { best = el; area = r.width * r.height; }
    }
    return best;
  };
  const box = () => {
    if (!scroller || !scroller.isConnected || Date.now() - scrollerAt > 2000) {
      scroller = findScroller();
      scrollerAt = Date.now();
    }
    return scroller;
  };
  const by = (x, y) => box().scrollBy(x, y);
  const to = (x, y) => {
    const b = box();
    b.scrollTo(x === null ? b.scrollLeft : x, y === null ? b.scrollTop : y);
  };

  // ---- the bar: o, t, s, / ----------------------------------------------------

  let barDone = null;
  const bar = (prompt, value, done) => {
    mount();
    $('prompt').textContent = prompt;
    $('input').value = value;
    barDone = done;
    $('bar').hidden = false;
    $('input').focus();
  };
  const closeBar = () => {
    $('bar').hidden = true;
    $('input').blur();
    barDone = null;
  };
  $('input').addEventListener('keydown', (e) => {
    e.stopPropagation();
    if (e.key === 'Enter') {
      const v = $('input').value, done = barDone;
      e.preventDefault();
      closeBar();
      if (v.trim() && done) done(v);
    } else if (e.key === 'Escape') {
      e.preventDefault();
      closeBar();
    }
  });

  // what to hand surf's loaduri: a URL as typed, else a Google search through
  // surf's searchengines ("g foo"); "g foo" and " foo" (DuckDuckGo) pass through
  const target = (text) => {
    if (text.startsWith(' ') || text.startsWith('g ')) return text;
    text = text.trim();
    if (/^[a-z][a-z0-9+.-]*:/i.test(text)) return text;
    if (!/\s/.test(text) &&
        (/\.[a-z]{2,}(?:[/:?#]|$)/i.test(text) || /^localhost(?:[:/]|$)/.test(text)))
      return text;
    return 'g ' + text;
  };

  // ---- hints: f, F, ;y --------------------------------------------------------

  const CLICKABLE = 'a[href],area[href],button,input:not([type=hidden]),textarea,select,' +
    'summary,label[for],[onclick],[role=button],[role=link],[role=tab],[role=checkbox],' +
    '[role=menuitem],[role=option],[contenteditable=""],[contenteditable=true],' +
    '[tabindex]:not([tabindex="-1"])';
  let hints = null;
  const label = (i, n) => {
    let s = '';
    for (let j = 0; j < n; j++, i = Math.floor(i / HINTCHARS.length))
      s = HINTCHARS[i % HINTCHARS.length] + s;
    return s;
  };
  const hint = (action) => {
    const els = [...document.querySelectorAll(CLICKABLE)].filter(visible);
    if (!els.length) return;
    let n = 1;
    while (HINTCHARS.length ** n < els.length) n++;
    mount();
    const layer = $('hints');
    layer.textContent = '';
    hints = { action, typed: '', items: els.map((el, i) => {
      const r = el.getClientRects()[0], div = document.createElement('span');
      div.className = 'hint';
      div.style.left = Math.max(0, r.left) + 'px';
      div.style.top = Math.max(0, r.top) + 'px';
      div.textContent = label(i, n);
      layer.appendChild(div);
      return { el, label: div.textContent, div };
    }) };
  };
  const endHints = () => {
    hints = null;
    $('hints').textContent = '';
  };
  const follow = (action, el) => {
    if (action === 'yank') {
      if (el.href) post('yank:' + el.href);
    } else if (action === 'tab' && el.href) {
      post('tabopen:' + el.href);
    } else if (editable(el)) {
      el.focus();
    } else {
      el.focus({ preventScroll: true });
      el.click();
    }
  };
  const hintKey = (e) => {
    stop(e);
    if (e.key === 'Escape') return endHints();
    if (e.key === 'Backspace') hints.typed = hints.typed.slice(0, -1);
    else if (e.key.length === 1 && HINTCHARS.includes(e.key.toLowerCase()))
      hints.typed += e.key.toLowerCase();
    else return;
    const left = hints.items.filter((h) => h.label.startsWith(hints.typed));
    for (const h of hints.items) {
      const on = h.label.startsWith(hints.typed);
      h.div.hidden = !on;
      if (on) h.div.innerHTML = '<b>' + hints.typed + '</b>' + h.label.slice(hints.typed.length);
    }
    if (left.length === 1 && left[0].label === hints.typed) {
      const { action } = hints;
      endHints();
      follow(action, left[0].el);
    } else if (!left.length) {
      endHints();
    }
  };

  // ---- other commands ---------------------------------------------------------

  const focusInput = () => {
    const el = [...document.querySelectorAll('input,textarea,[contenteditable=""],[contenteditable=true]')]
      .find((x) => editable(x) && visible(x));
    if (!el) return;
    el.focus();
    if (typeof el.setSelectionRange === 'function' && typeof el.value === 'string')
      try { el.setSelectionRange(el.value.length, el.value.length); } catch (_) { /* number etc. */ }
  };
  const up = () => {
    const u = new URL(location.href);
    u.search = '';
    u.hash = '';
    u.pathname = u.pathname.replace(/\/[^/]*\/?$/, '/') || '/';
    location.href = u.href;
  };
  const followPage = (rel, words) => {
    const link = document.querySelector(`link[rel~=${rel}][href],a[rel~=${rel}][href]`) ||
      [...document.querySelectorAll('a[href]')].reverse()
        .find((a) => visible(a) && words.test(a.textContent.trim()));
    if (link) location.href = link.href;
  };

  const binds = {
    j: () => by(0, LINE), k: () => by(0, -LINE),
    h: () => by(-COLUMN, 0), l: () => by(COLUMN, 0),
    'C-d': () => by(0, innerHeight / 2), 'C-u': () => by(0, -innerHeight / 2),
    gg: () => to(null, 0), G: () => to(null, box().scrollHeight),
    '^': () => to(0, null), $: () => to(box().scrollWidth, null),
    H: () => history.back(), L: () => history.forward(),
    // surf's reload: on its crash page (surf-crash.diff) it loads what crashed
    r: () => post('reload'),
    R: () => post('reloadhard'), x: () => window.stop(),
    f: () => hint('open'), F: () => hint('tab'), ';y': () => hint('yank'),
    o: () => bar('open', '', (v) => post('open:' + target(v))),
    O: () => bar('open', location.href, (v) => post('open:' + target(v))),
    t: () => bar('tabopen', '', (v) => post('tabopen:' + target(v))),
    T: () => bar('tabopen', location.href, (v) => post('tabopen:' + target(v))),
    s: () => bar('search', '', (v) => post('open:g ' + v.trim())),
    S: () => bar('search (new tab)', '', (v) => post('tabopen:g ' + v.trim())),
    yy: () => post('yank:' + location.href),
    p: () => post('paste'), P: () => post('tabpaste'),
    d: () => post('close'), u: () => post('undo'),
    J: () => post('tabprev'), K: () => post('tabnext'),
    gT: () => post('tabprev'), gt: () => post('tabnext'),
    '/': () => bar('find', '', (v) => post('find:' + v)),
    n: () => post('findnext'), N: () => post('findprev'),
    gi: focusInput, gu: up, gU: () => { location.href = location.origin + '/'; },
    ']]': () => followPage('next', /^(next|more|›|»|>|→)/i),
    '[[': () => followPage('prev', /^(prev|previous|‹|«|<|←)/i),
  };
  const prefixes = new Set(Object.keys(binds).flatMap((b) =>
    [...b].map((_, i) => b.slice(0, i)).filter(Boolean)));

  // ---- keys -------------------------------------------------------------------

  let mode = 'normal', keys = '';
  const stop = (e) => {
    e.preventDefault();
    e.stopImmediatePropagation();
  };
  const name = (e) => {
    if (['Shift', 'Control', 'Alt', 'Meta', 'Super', 'Hyper'].includes(e.key)) return null;
    if (e.altKey || e.metaKey) return null;
    return e.ctrlKey ? 'C-' + e.key.toLowerCase() : e.key;
  };

  addEventListener('keydown', (e) => {
    if (e.isComposing) return;
    if (e.key === 'Escape' && e.shiftKey) {
      stop(e);
      mode = mode === 'ignore' ? 'normal' : 'ignore';
      mount();
      $('badge').hidden = mode !== 'ignore';
      return;
    }
    if (mode === 'ignore') return;
    if (active() === host) return; // the bar has the keys
    if (hints) return hintKey(e);
    const a = active();
    if (editable(a)) {
      if (e.key === 'Escape') { a.blur(); stop(e); }
      return;
    }
    const k = name(e);
    if (!k) return;
    if (k === 'Escape') {
      keys = '';
      post('findclear');
      return;
    }
    keys += k;
    if (binds[keys]) {
      const run = binds[keys];
      keys = '';
      stop(e);
      run();
    } else if (prefixes.has(keys)) {
      stop(e);
    } else {
      const retry = keys.length > k.length;
      keys = '';
      if (retry && (binds[k] || prefixes.has(k))) {
        stop(e);
        keys = binds[k] ? '' : k;
        if (binds[k]) binds[k]();
      }
    }
  }, true);
})();
