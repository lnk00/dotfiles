// Modal keys, qutebrowser style. Runs in every http(s) page, in the page script's
// own (isolated) world, before the page's scripts, so its key listener comes first.
//
// Normal mode: the keys below act and the page never sees them.
// Text fields: a focused field starts in Vim's normal mode (keys move and edit,
// the character under the cursor is selected as Vim's block cursor); i, a, I, A,
// o, O and the change commands start insert mode, Esc goes back to normal mode,
// Esc in normal mode leaves the field. gi focuses the first field in insert mode.
// Insert mode: every key goes to the page. i outside a field starts it for the
// whole page (a badge shows it); Esc leaves it.
// Hints: f puts a label on everything clickable in view, typing one clicks it;
// F opens a link in a new background tab instead. Esc or Backspace to step back.
// Keys with Ctrl, Alt or Super pass through, except Ctrl+d / Ctrl+u (and Ctrl+r,
// redo, in a field).
(() => {
  if (window.top !== window) return;
  const bridge = globalThis.ardiaPluginBridge;

  // keys that run an Ardia command, through the plugin (main.js)
  const COMMANDS = {
    o: "focusCommandBar", // the command bar, for this tab
    O: "newTab", // a new tab (its page or the command bar: Settings › Tabs)
    b: "searchTabs", // browse the open tabs
    T: "searchTabs",
    J: "nextTab",
    K: "previousTab",
    H: "back",
    L: "forward",
    d: "closeTab",
    u: "reopenClosedTab",
    r: "reload",
  };
  const LINE = 60; // px, j and k
  const SEQUENCE_MS = 1000; // time for the second key of gg and gi
  const HINT_CHARS = "asdfghjkl"; // qutebrowser's hints.chars

  let insert = false; // insert mode: keys go to the page
  let insertFor = null; // "page" (by i) or the field it was started in
  let pending = ""; // "g" after a first g
  let pendingTimer = 0;
  const swallowed = new Set(); // codes whose keyup the page mustn't see either

  function activeElement() {
    let el = document.activeElement;
    while (el && el.shadowRoot && el.shadowRoot.activeElement) {
      el = el.shadowRoot.activeElement;
    }
    return el;
  }

  // input types you type text into; el.type reads "text" for unknown ones
  const TEXT_TYPES = new Set([
    "text", "search", "email", "url", "tel", "password", "number",
    "date", "datetime-local", "month", "time", "week",
  ]);

  // where keys belong to the page: text fields and drop-down lists
  function editable(el) {
    if (!el) return false;
    if (el.isContentEditable) return true;
    if (el.tagName === "TEXTAREA" || el.tagName === "SELECT") return true;
    return el.tagName === "INPUT" && TEXT_TYPES.has(el.type);
  }

  // a text field you can type into now
  function typable(el) {
    if (!el || el.disabled || el.readOnly) return false;
    if (el.isContentEditable) return true;
    if (el.tagName === "TEXTAREA") return true;
    return el.tagName === "INPUT" && TEXT_TYPES.has(el.type);
  }

  // every match of selector in root and in the open shadow roots inside it
  function deepQuery(root, selector, out = []) {
    out.push(...root.querySelectorAll(selector));
    for (const el of root.querySelectorAll("*")) {
      if (el.shadowRoot) deepQuery(el.shadowRoot, selector, out);
    }
    return out;
  }

  // what j/k/gg/G move: the scrollable box in the middle of the window
  // (Gmail, Slack and other apps scroll an inner box), else the page
  function scroller() {
    let el = document.elementFromPoint(innerWidth / 2, innerHeight / 2);
    while (el && el !== document.body && el !== document.documentElement) {
      const overflow = getComputedStyle(el).overflowY;
      if (/auto|scroll|overlay/.test(overflow) && el.scrollHeight > el.clientHeight) {
        return el;
      }
      el = el.parentElement;
    }
    return document.scrollingElement || document.documentElement;
  }

  function scroll(by) {
    scroller().scrollBy({ top: by, behavior: "instant" });
  }

  // ---- badge and note, in Neovim's dark palette as mako: text on the
  // background, a coloured border ----

  function label(bottom, border) {
    const host = document.createElement("div");
    const root = host.attachShadow({ mode: "closed" });
    const text = document.createElement("div");
    text.style.cssText =
      `position:fixed;left:8px;bottom:${bottom}px;z-index:2147483647;padding:2px 8px;` +
      "font:12px monospace;color:#e0e2ea;background:#14161b;border-radius:4px;" +
      `box-shadow:0 0 0 1px ${border};pointer-events:none`;
    root.append(text);
    host.text = text;
    document.documentElement.append(host);
    return host;
  }

  // the mode, bottom left: -- INSERT -- (green) or -- VISUAL -- (blue)
  let badge = null;
  function showBadge(text) {
    if (badge) {
      badge.remove();
      badge = null;
    }
    if (!text) return;
    badge = label(8, text === "-- INSERT --" ? "#b3f6c0" : "#a6dbff");
    badge.text.textContent = text;
  }

  function setInsert(on, target = "page") {
    insert = on;
    insertFor = on ? target : null;
    showBadge(on ? "-- INSERT --" : null);
  }

  // a note with a red border for 3 s, when something can't be done
  let note = null;
  let noteTimer = 0;
  function showNote(text) {
    if (!note) note = label(32, "#ffc0b9");
    note.text.textContent = text;
    clearTimeout(noteTimer);
    noteTimer = setTimeout(() => {
      note.remove();
      note = null;
    }, 3000);
  }

  // asks the plugin (main.js) for something; says so when it can't be done
  const ANSWER_MS = 2000;
  function ask(topic, payload, what) {
    if (!bridge) {
      showNote("modal: no plugin bridge in this page");
      return;
    }
    let answered = false;
    const timer = setTimeout(() => {
      if (!answered) showNote(`modal: no answer from the plugin (${what})`);
    }, ANSWER_MS);
    const settle = (problem) => {
      answered = true;
      clearTimeout(timer);
      if (problem) showNote(`modal: ${what}: ${problem}`);
    };
    bridge.request(topic, payload).then(
      (answer) => settle(answer && answer.error),
      (error) => settle(String((error && error.message) || error)),
    );
  }

  const run = (command) => ask("run", { command }, command);
  const openTab = (url) => ask("open", { url }, "open in a new tab");

  // ---- Vim in text fields ----
  //
  // input and textarea: h l 0 ^ $ w b e W B E f F t T ; , j k gg G with counts;
  // d c y with a motion or iw aw i" a" i' a' i` a` i( a( ib ab i[ a[ i{ a{ iB aB
  // i< a<; dd cc yy x X s S D C r J ~ p P u Ctrl+r; v (visual) then a motion and
  // d c y x s; i a I A o O. Yanks and deletes go to one register, as Vim's
  // unnamed one; p and P paste it (Ctrl+V and Ctrl+C still use the clipboard).
  // contenteditable (rich editors): the same through the browser's selection,
  // but for f t ; , r J ~ and the quote and bracket objects.
  // Inputs without a cursor to move (email, number, date): i a I A o O only.
  // Code editors (Monaco, CodeMirror, Ace) keep their own keys.

  const CODE_EDITORS = ".monaco-editor, .CodeMirror, .cm-editor, .ace_editor";
  const SELECTABLE = new Set(["text", "search", "url", "tel", "password"]);

  const codeEditor = (el) => Boolean(el && el.closest && el.closest(CODE_EDITORS));

  // "text" (input, textarea), "rich" (contenteditable), "plain" (no cursor) or null
  function fieldKind(el) {
    if (!el || el.disabled || codeEditor(el)) return null;
    if (el.tagName === "TEXTAREA") return "text";
    if (el.tagName === "INPUT") {
      if (SELECTABLE.has(el.type)) return "text";
      return TEXT_TYPES.has(el.type) ? "plain" : null;
    }
    return el.isContentEditable ? "rich" : null;
  }

  const vim = {
    count: "", // digits typed before the command
    opCount: "", // digits typed before the operator
    op: "", // d, c or y, waiting for its motion
    wait: "", // a key waiting for the next one: g, f F t T, r, or i/a of an object
    find: null, // the last f F t T, for ; and ,
    visual: null, // { anchor, head } in visual mode (text fields)
    want: null, // the column j and k aim for
    register: { text: "", lines: false },
  };

  function vimReset() {
    vim.count = "";
    vim.opCount = "";
    vim.op = "";
    vim.wait = "";
  }

  // the count of the command: 3dw, d3w and 2d3w (6) all work
  function takeCount() {
    const given = Boolean(vim.count || vim.opCount);
    const n = parseInt(vim.opCount || "1", 10) * parseInt(vim.count || "1", 10);
    vim.count = "";
    vim.opCount = "";
    return { n, given };
  }

  // -- input and textarea: the value as a string, the cursor as an offset --

  const WORD = /[\p{L}\p{N}_]/u;
  // 0 blank, 1 word, 2 punctuation (W, B, E: every non-blank is a word)
  function charClass(c, big) {
    if (c === undefined) return -1;
    if (/\s/.test(c)) return 0;
    return big || WORD.test(c) ? 1 : 2;
  }
  const isSpace = (c) => c === " " || c === "\t";
  const lineStart = (s, p) => (p <= 0 ? 0 : s.lastIndexOf("\n", p - 1) + 1);
  function lineEnd(s, p) {
    const i = s.indexOf("\n", p);
    return i < 0 ? s.length : i;
  }
  // the last place normal mode's cursor may sit on in p's line
  const lastChar = (s, p) => Math.max(lineStart(s, p), lineEnd(s, p) - 1);
  function firstNonBlank(s, p) {
    let i = lineStart(s, p);
    const end = lineEnd(s, p);
    while (i < end && isSpace(s[i])) i++;
    return Math.min(i, lastChar(s, p));
  }
  // the start of line number line (1 is the first), or of the last line
  function lineNumberStart(s, line) {
    let start = 0;
    for (let k = 1; k < line; k++) {
      const end = lineEnd(s, start);
      if (end >= s.length) break;
      start = end + 1;
    }
    return start;
  }

  function nextWord(s, p, big) {
    const n = s.length;
    let i = p;
    const c = charClass(s[i], big);
    if (c > 0) while (i < n && charClass(s[i], big) === c) i++;
    while (i < n && charClass(s[i], big) === 0) {
      if (i > p && s[i] === "\n" && s[i - 1] === "\n") break; // an empty line counts
      i++;
    }
    return i;
  }

  function wordEnd(s, p, big) {
    const n = s.length;
    let i = p + 1;
    while (i < n && charClass(s[i], big) === 0) i++;
    if (i >= n) return Math.max(n - 1, 0);
    const c = charClass(s[i], big);
    while (i + 1 < n && charClass(s[i + 1], big) === c) i++;
    return i;
  }

  function prevWord(s, p, big) {
    let i = p - 1;
    while (i > 0 && charClass(s[i], big) === 0) {
      if (s[i] === "\n" && s[i - 1] === "\n") return i;
      i--;
    }
    if (i <= 0) return 0;
    const c = charClass(s[i], big);
    while (i > 0 && charClass(s[i - 1], big) === c) i--;
    return i;
  }

  // f F t T in p's line; again: a repeat (; , or a count), which steps over the
  // character t and T stopped next to
  function findIn(s, p, key, ch, again) {
    const start = lineStart(s, p);
    const end = lineEnd(s, p);
    if (key === "f" || key === "t") {
      let i = s.indexOf(ch, p + 1);
      if (again && key === "t" && i === p + 1) i = s.indexOf(ch, p + 2);
      if (i < 0 || i >= end) return null;
      return key === "f" ? i : i - 1;
    }
    let i = p > 0 ? s.lastIndexOf(ch, p - 1) : -1;
    if (again && key === "T" && i === p - 1) i = p > 1 ? s.lastIndexOf(ch, p - 2) : -1;
    if (i < start) return null;
    return key === "F" ? i : i + 1;
  }

  // where a motion goes from p: { to, inclusive, lines, end, word } or null
  function textMotion(s, p, key, n, given, ch) {
    let to = p;
    switch (key) {
      case "h":
        return { to: Math.max(lineStart(s, p), p - n) };
      case "l":
        return { to: Math.min(lineEnd(s, p), p + n) };
      case "0":
        return { to: lineStart(s, p) };
      case "^":
        return { to: firstNonBlank(s, p) };
      case "$":
        for (let k = 1; k < n && lineEnd(s, to) < s.length; k++) to = lineEnd(s, to) + 1;
        return { to: lastChar(s, to), end: lineEnd(s, to) };
      case "w":
      case "W":
        for (let k = 0; k < n; k++) to = nextWord(s, to, key === "W");
        return { to, word: true };
      case "b":
      case "B":
        for (let k = 0; k < n; k++) to = prevWord(s, to, key === "B");
        return { to };
      case "e":
      case "E":
        for (let k = 0; k < n; k++) to = wordEnd(s, to, key === "E");
        return { to, inclusive: true };
      case "f":
      case "F":
      case "t":
      case "T":
      case ";":
      case ",": {
        let find = { key, ch };
        if (key === ";" || key === ",") {
          if (!vim.find) return null;
          const turn = { f: "F", F: "f", t: "T", T: "t" };
          find = { key: key === ";" ? vim.find.key : turn[vim.find.key], ch: vim.find.ch };
        } else {
          vim.find = find;
        }
        for (let k = 0; k < n; k++) {
          const next = findIn(s, to, find.key, find.ch, k > 0 || key === ";" || key === ",");
          if (next === null) return null;
          to = next;
        }
        return { to, inclusive: find.key === "f" || find.key === "t" };
      }
      case "j":
      case "k": {
        const col = vim.want ?? p - lineStart(s, p);
        let start = lineStart(s, p);
        for (let k = 0; k < n; k++) {
          if (key === "j") {
            const end = lineEnd(s, start);
            if (end >= s.length) {
              if (k === 0) return null;
              break;
            }
            start = end + 1;
          } else {
            if (start === 0) {
              if (k === 0) return null;
              break;
            }
            start = lineStart(s, start - 1);
          }
        }
        return { to: Math.min(start + col, lastChar(s, start)), lines: true, col };
      }
      case "G":
      case "gg": {
        const line = given ? n : key === "gg" ? 1 : Infinity;
        return { to: firstNonBlank(s, lineNumberStart(s, line)), lines: true };
      }
      default:
        return null;
    }
  }

  // the range [a, b) of a text object around p: iw aw iW aW, quotes, brackets
  const PAIRS = { "(": "()", ")": "()", b: "()", "[": "[]", "]": "[]", "{": "{}", "}": "{}", B: "{}", "<": "<>", ">": "<>" };
  function textObject(s, p, around, ch) {
    if (ch === "w" || ch === "W") {
      const big = ch === "W";
      const c = charClass(s[p], big);
      const same = (i) => i >= 0 && i < s.length && s[i] !== "\n" && charClass(s[i], big) === c;
      let a = p;
      let b = p;
      while (same(a - 1)) a--;
      while (same(b + 1)) b++;
      b += 1;
      if (around) {
        let e = b;
        while (e < s.length && isSpace(s[e])) e++;
        if (e > b && c !== 0) b = e;
        else while (a > lineStart(s, a) && isSpace(s[a - 1])) a--;
      }
      return { a, b };
    }
    if (ch === '"' || ch === "'" || ch === "`") {
      const start = lineStart(s, p);
      const end = lineEnd(s, p);
      const quotes = [];
      for (let i = start; i < end; i++) if (s[i] === ch && s[i - 1] !== "\\") quotes.push(i);
      for (let k = 0; k + 1 < quotes.length; k += 2) {
        const [q1, q2] = [quotes[k], quotes[k + 1]];
        if (q2 >= p) return around ? { a: q1, b: q2 + 1 } : { a: q1 + 1, b: q2 };
      }
      return null;
    }
    const pair = PAIRS[ch];
    if (!pair) return null;
    const [open, close] = pair;
    let depth = 0;
    let o = -1;
    for (let i = s[p] === close ? p - 1 : p; i >= 0; i--) {
      if (s[i] === close) depth++;
      else if (s[i] === open) {
        if (depth === 0) {
          o = i;
          break;
        }
        depth--;
      }
    }
    if (o < 0) return null;
    depth = 0;
    for (let i = o + 1; i < s.length; i++) {
      if (s[i] === open) depth++;
      else if (s[i] === close) {
        if (depth === 0) return around ? { a: o, b: i + 1 } : { a: o + 1, b: i };
        depth--;
      }
    }
    return null;
  }

  // replace [a, b) with text as typing would (undo works, the page's scripts see
  // an input event)
  function replaceText(el, a, b, text) {
    if (el.readOnly) return;
    el.setSelectionRange(a, b);
    if (text ? document.execCommand("insertText", false, text) : a === b || document.execCommand("delete")) {
      return;
    }
    el.setRangeText(text, a, b, "end");
    el.dispatchEvent(new InputEvent("input", { bubbles: true }));
  }

  // normal mode's cursor at p: the character there selected, as a block
  function placeText(el, p) {
    const s = el.value;
    const q = Math.max(0, Math.min(p, lastChar(s, Math.min(p, s.length))));
    if (q < s.length && s[q] !== "\n") el.setSelectionRange(q, q + 1, "forward");
    else el.setSelectionRange(q, q);
  }

  function showVisual(el) {
    const { anchor, head } = vim.visual;
    const s = el.value;
    const a = Math.min(anchor, head);
    const b = Math.min(Math.max(anchor, head) + 1, s.length);
    el.setSelectionRange(a, Math.max(a, b), head < anchor ? "backward" : "forward");
  }

  function enterInsert(el, p) {
    vimReset();
    vim.visual = null;
    if (p !== null) el.setSelectionRange(p, p);
    setInsert(true, el);
  }

  // a delete or change of [a, b) (lines: whole lines), into the register
  function textCut(el, op, a, b, lines, p) {
    const s = el.value;
    vim.register = { text: s.slice(a, b), lines };
    if (op === "y") {
      placeText(el, lines ? p : a);
      return;
    }
    if (lines && op === "d") {
      if (b < s.length) b += 1;
      else if (a > 0) a -= 1;
      replaceText(el, a, b, "");
      const v = el.value;
      placeText(el, firstNonBlank(v, Math.min(a, v.length)));
      return;
    }
    replaceText(el, a, b, "");
    if (op === "c") enterInsert(el, a);
    else placeText(el, a);
  }

  // the end of cw from p: Vim's cw changes to the end of the word, as ce
  function changeWordEnd(s, p, n, big) {
    let e = p;
    const c = charClass(s[p], big);
    while (e + 1 < s.length && s[e + 1] !== "\n" && charClass(s[e + 1], big) === c) e++;
    for (let k = 1; k < n; k++) e = wordEnd(s, e, big);
    return e + 1;
  }

  function textOperate(el, op, p, m, key, n) {
    const s = el.value;
    let a;
    let b;
    if (m.lines) {
      a = lineStart(s, Math.min(p, m.to));
      b = lineEnd(s, Math.max(p, m.to));
    } else if (m.to < p) {
      a = m.to;
      b = p;
    } else {
      a = p;
      b = m.end ?? (m.inclusive ? m.to + 1 : m.to);
      if (m.word) {
        if (op === "c" && charClass(s[p]) > 0) b = changeWordEnd(s, p, n, key === "W");
        const end = lineEnd(s, a);
        if (b > end && a < end) b = end; // dw on a line's last word keeps the line break
      }
    }
    textCut(el, op, a, Math.min(b, s.length), Boolean(m.lines), p);
  }

  function textPaste(el, p, after, n) {
    const { text, lines } = vim.register;
    if (!text) return;
    const s = el.value;
    if (lines) {
      const at = after ? lineEnd(s, p) : lineStart(s, p);
      const block = Array(n).fill(text).join("\n");
      replaceText(el, at, at, after ? `\n${block}` : `${block}\n`);
      placeText(el, firstNonBlank(el.value, after ? at + 1 : at));
      return;
    }
    const at = after && p < lineEnd(s, p) ? p + 1 : p;
    const all = text.repeat(n);
    replaceText(el, at, at, all);
    placeText(el, at + all.length - 1);
  }

  // a key in normal (or visual) mode in an input or textarea
  function textKey(el, key) {
    const s = el.value;
    const visual = vim.visual;
    // a selection made with the mouse (or the block cursor): its start
    const p = visual ? visual.head : el.selectionStart;
    const selected = !visual && el.selectionEnd - el.selectionStart > 1;

    if (vim.wait) {
      const wait = vim.wait;
      vim.wait = "";
      if (wait === "g") {
        if (key === "g") return textMove(el, s, p, "gg");
        if (key === "i") return enterInsert(el, p);
        vimReset();
        return;
      }
      if (wait === "r") {
        const { n } = takeCount();
        if (p + n <= lineEnd(s, p)) {
          replaceText(el, p, p + n, key.repeat(n));
          placeText(el, p + n - 1);
        }
        return;
      }
      if (wait === "i" || wait === "a") {
        const op = vim.op;
        vimReset();
        const range = textObject(s, p, wait === "a", key);
        if (!range) return;
        if (visual) {
          vim.visual = { anchor: range.a, head: Math.max(range.a, range.b - 1) };
          return showVisual(el);
        }
        return textCut(el, op, range.a, range.b, false, p);
      }
      return textMove(el, s, p, wait, key); // f F t T and their character
    }

    if (/^[1-9]$/.test(key) || (key === "0" && vim.count)) {
      vim.count += key;
      return;
    }

    // visual mode: d x y c s act on the selection, o goes to its other end
    if (visual && "dxycs".includes(key)) {
      const a = el.selectionStart;
      const b = el.selectionEnd;
      vim.visual = null;
      vimReset();
      showBadge(null);
      return textCut(el, key === "x" ? "d" : key === "s" ? "c" : key, a, b, false, a);
    }
    if (visual && key === "o") {
      vim.visual = { anchor: visual.head, head: visual.anchor };
      return showVisual(el);
    }
    // visual mode: i and a start a text object (viw, va")
    if (visual && (key === "i" || key === "a")) {
      vim.wait = key;
      return;
    }
    // a selection made with the mouse: d x y c s act on it too
    if (selected && "dxycs".includes(key)) {
      vimReset();
      const a = el.selectionStart;
      return textCut(el, key === "x" ? "d" : key === "s" ? "c" : key, a, el.selectionEnd, false, a);
    }

    if (vim.op) {
      if (key === vim.op) {
        // dd cc yy: whole lines, with a count
        const { n } = takeCount();
        let end = p;
        for (let k = 1; k < n && lineEnd(s, end) < s.length; k++) end = lineEnd(s, end) + 1;
        const op = vim.op;
        vimReset();
        return textCut(el, op, lineStart(s, p), lineEnd(s, end), op !== "c", p);
      }
      if (key === "i" || key === "a") {
        vim.wait = key;
        return;
      }
    }

    switch (key) {
      case "g":
      case "f":
      case "F":
      case "t":
      case "T":
      case "r":
        vim.wait = key;
        return;
      case "d":
      case "c":
      case "y":
        vim.op = key;
        vim.opCount = vim.count;
        vim.count = "";
        return;
      case "v":
        vimReset();
        if (visual) {
          vim.visual = null;
          showBadge(null);
          return placeText(el, p);
        }
        vim.visual = { anchor: p, head: p };
        showBadge("-- VISUAL --");
        return showVisual(el);
      case "i":
        return enterInsert(el, p);
      case "a":
        return enterInsert(el, p < lineEnd(s, p) ? p + 1 : p);
      case "I":
        return enterInsert(el, firstNonBlank(s, p));
      case "A":
        return enterInsert(el, lineEnd(s, p));
      case "o":
      case "O": {
        if (el.tagName !== "TEXTAREA") return enterInsert(el, key === "o" ? s.length : 0);
        const at = key === "o" ? lineEnd(s, p) : lineStart(s, p);
        replaceText(el, at, at, "\n");
        return enterInsert(el, key === "o" ? at + 1 : at);
      }
      case "x":
      case "s": {
        const { n } = takeCount();
        const b = Math.min(p + n, lineEnd(s, p));
        if (b > p || key === "s") textCut(el, key === "x" ? "d" : "c", p, b, false, p);
        return;
      }
      case "X": {
        const { n } = takeCount();
        const a = Math.max(lineStart(s, p), p - n);
        if (a < p) textCut(el, "d", a, p, false, p);
        return;
      }
      case "D":
      case "C":
        vimReset();
        return textCut(el, key === "D" ? "d" : "c", p, lineEnd(s, p), false, p);
      case "S":
        vimReset();
        return textCut(el, "c", lineStart(s, p), lineEnd(s, p), false, p);
      case "J": {
        const { n } = takeCount();
        let at = p;
        for (let k = 0; k < Math.max(1, n - 1); k++) {
          const v = el.value;
          const end = lineEnd(v, at);
          if (end >= v.length) break;
          let next = end + 1;
          while (next < v.length && isSpace(v[next])) next++;
          const glue = end > lineStart(v, end) && !isSpace(v[end - 1]) && next < lineEnd(v, next) ? " " : "";
          replaceText(el, end, next, glue);
          at = end;
        }
        return placeText(el, at);
      }
      case "~": {
        const { n } = takeCount();
        const b = Math.min(p + n, lineEnd(s, p));
        const swapped = [...s.slice(p, b)]
          .map((c) => (c === c.toUpperCase() ? c.toLowerCase() : c.toUpperCase()))
          .join("");
        if (b > p) replaceText(el, p, b, swapped);
        return placeText(el, b);
      }
      case "p":
      case "P": {
        const { n } = takeCount();
        vimReset();
        return textPaste(el, p, key === "p", n);
      }
      case "u": {
        const { n } = takeCount();
        for (let k = 0; k < n; k++) document.execCommand("undo");
        return placeText(el, el.selectionStart);
      }
      default:
        return textMove(el, s, p, key);
    }
  }

  // a motion: moves the cursor, extends the visual selection, or ends an operator
  function textMove(el, s, p, key, ch) {
    const { n, given } = takeCount();
    const m = textMotion(s, p, key, n, given, ch);
    const op = vim.op;
    vimReset();
    if (!m) return;
    if (key === "j" || key === "k") vim.want = m.col;
    else vim.want = key === "$" ? Infinity : null;
    if (op) return textOperate(el, op, p, m, key, n);
    if (vim.visual) {
      vim.visual.head = Math.min(m.to, Math.max(s.length - 1, 0));
      return showVisual(el);
    }
    placeText(el, m.to);
  }

  // -- contenteditable: moves through the browser's selection --

  function richSelection(el) {
    const root = el.getRootNode();
    return (root !== document && root.getSelection && root.getSelection()) || getSelection();
  }

  // the block cursor: the character after the caret selected, unless that is the
  // end of a line
  function richBlock(sel) {
    if (!sel.rangeCount) return;
    sel.collapseToStart();
    sel.modify("extend", "forward", "character");
    const text = sel.toString();
    if (!text || text.includes("\n")) sel.collapseToStart();
  }

  // Selection.modify steps for each motion (on Linux, forward word goes to the
  // end of a word)
  const RICH_MOVES = {
    h: [["backward", "character"]],
    l: [["forward", "character"]],
    w: [["forward", "word"], ["forward", "word"], ["backward", "word"]],
    W: [["forward", "word"], ["forward", "word"], ["backward", "word"]],
    b: [["backward", "word"]],
    B: [["backward", "word"]],
    e: [["forward", "word"]],
    E: [["forward", "word"]],
    0: [["backward", "lineboundary"]],
    "^": [["backward", "lineboundary"]],
    $: [["forward", "lineboundary"]],
    j: [["forward", "line"]],
    k: [["backward", "line"]],
    gg: [["backward", "documentboundary"]],
    G: [["forward", "documentboundary"]],
  };

  function richSteps(sel, how, key, n) {
    const steps = RICH_MOVES[key];
    for (let k = 0; k < n; k++) for (const [direction, unit] of steps) sel.modify(how, direction, unit);
  }

  // whether the caret is at the start (dir backward) or end of its paragraph
  function atBoundary(sel, direction) {
    const probe = sel.getRangeAt(0).cloneRange();
    sel.modify("extend", direction, "character");
    const text = sel.toString();
    sel.removeAllRanges();
    sel.addRange(probe);
    return !text || text.includes("\n");
  }

  function richCut(el, sel, op, lines) {
    vim.register = { text: sel.toString(), lines };
    if (op === "y") {
      sel.collapseToStart();
      return richBlock(sel);
    }
    if (!sel.isCollapsed) document.execCommand("delete");
    if (op === "c") return enterInsert(el, null);
    richBlock(sel);
  }

  function richKey(el, key) {
    const sel = richSelection(el);
    if (!sel.rangeCount) return;
    const visual = vim.visual;
    const selected = !visual && sel.toString().length > 1;

    if (vim.wait) {
      const wait = vim.wait;
      vim.wait = "";
      if (wait === "g") {
        if (key === "g") return richMove(el, sel, "gg");
        if (key === "i") {
          sel.collapseToStart();
          return enterInsert(el, null);
        }
        return vimReset();
      }
      if ((wait === "i" || wait === "a") && (key === "w" || key === "W")) {
        // the word under the cursor (and the blanks after it, for aw)
        const op = vim.op;
        vimReset();
        sel.collapseToStart();
        sel.modify("move", "forward", "character");
        sel.modify("move", "backward", "word");
        sel.modify("extend", "forward", "word");
        if (wait === "a") {
          sel.modify("extend", "forward", "word");
          sel.modify("extend", "backward", "word");
        }
        if (visual) return;
        return richCut(el, sel, op, false);
      }
      return vimReset();
    }

    if (/^[1-9]$/.test(key) || (key === "0" && vim.count)) {
      vim.count += key;
      return;
    }

    if ((visual || selected) && "dxycs".includes(key)) {
      vim.visual = null;
      vimReset();
      showBadge(null);
      return richCut(el, sel, key === "x" ? "d" : key === "s" ? "c" : key, false);
    }
    if (visual && (key === "i" || key === "a")) {
      vim.wait = key;
      return;
    }

    if (vim.op) {
      const op = vim.op;
      if (key === op) {
        // dd cc yy: whole paragraphs
        const { n } = takeCount();
        vimReset();
        sel.collapseToStart();
        sel.modify("move", "backward", "paragraphboundary");
        sel.modify("extend", "forward", "paragraphboundary");
        for (let k = 1; k < n; k++) {
          sel.modify("extend", "forward", "character");
          sel.modify("extend", "forward", "paragraphboundary");
        }
        if (op === "d") {
          // with the break after the paragraphs, or before them for the last one
          const length = sel.toString().length;
          sel.modify("extend", "forward", "character");
          if (sel.toString().length === length) {
            const range = sel.getRangeAt(0).cloneRange();
            sel.collapse(range.startContainer, range.startOffset);
            sel.modify("move", "backward", "character");
            sel.extend(range.endContainer, range.endOffset);
          }
        }
        return richCut(el, sel, op, op !== "c");
      }
      if (key === "i" || key === "a") {
        vim.wait = key;
        return;
      }
      if (RICH_MOVES[key]) {
        const { n } = takeCount();
        vimReset();
        sel.collapseToStart();
        if (op === "c" && (key === "w" || key === "W")) richSteps(sel, "extend", "e", n);
        else richSteps(sel, "extend", key, n);
        return richCut(el, sel, op, false);
      }
      return vimReset();
    }

    switch (key) {
      case "g":
        vim.wait = key;
        return;
      case "d":
      case "c":
      case "y":
        vim.op = key;
        vim.opCount = vim.count;
        vim.count = "";
        return;
      case "v":
        vimReset();
        if (visual) {
          vim.visual = null;
          showBadge(null);
          return richBlock(sel);
        }
        vim.visual = { anchor: true, head: true };
        showBadge("-- VISUAL --");
        return;
      case "i":
        sel.collapseToStart();
        return enterInsert(el, null);
      case "a":
        sel.collapseToEnd();
        return enterInsert(el, null);
      case "I":
      case "A":
        sel.collapseToStart();
        sel.modify("move", key === "I" ? "backward" : "forward", "lineboundary");
        return enterInsert(el, null);
      case "o":
      case "O":
        sel.collapseToStart();
        sel.modify("move", key === "o" ? "forward" : "backward", "lineboundary");
        document.execCommand("insertParagraph");
        if (key === "O") sel.modify("move", "backward", "character");
        return enterInsert(el, null);
      case "x":
      case "s":
      case "X": {
        const { n } = takeCount();
        sel.collapseToStart();
        for (let k = 0; k < n; k++) sel.modify("extend", key === "X" ? "backward" : "forward", "character");
        if (sel.toString().includes("\n")) sel.collapseToStart();
        return richCut(el, sel, key === "s" ? "c" : "d", false);
      }
      case "D":
      case "C":
        vimReset();
        sel.collapseToStart();
        sel.modify("extend", "forward", "lineboundary");
        return richCut(el, sel, key === "D" ? "d" : "c", false);
      case "S":
        vimReset();
        sel.collapseToStart();
        sel.modify("move", "backward", "lineboundary");
        sel.modify("extend", "forward", "lineboundary");
        return richCut(el, sel, "c", false);
      case "p":
      case "P": {
        const { n } = takeCount();
        const { text, lines } = vim.register;
        if (!text) return;
        if (lines) {
          sel.collapseToStart();
          sel.modify("move", key === "p" ? "forward" : "backward", "paragraphboundary");
          if (key === "p") document.execCommand("insertParagraph");
          document.execCommand("insertText", false, text);
          if (key === "P") document.execCommand("insertParagraph");
        } else {
          if (key === "p") sel.collapseToEnd();
          else sel.collapseToStart();
          document.execCommand("insertText", false, text.repeat(n));
          sel.modify("move", "backward", "character");
        }
        return richBlock(sel);
      }
      case "u": {
        const { n } = takeCount();
        for (let k = 0; k < n; k++) document.execCommand("undo");
        return richBlock(sel);
      }
      default:
        return richMove(el, sel, key);
    }
  }

  function richMove(el, sel, key) {
    const { n } = takeCount();
    vimReset();
    if (!RICH_MOVES[key]) return;
    if (vim.visual) return richSteps(sel, "extend", key, n);
    sel.collapseToStart();
    richSteps(sel, "move", key, n);
    // e and $ end after the character; the cursor sits on it
    if ((key === "e" || key === "E" || key === "$") && !atBoundary(sel, "backward")) {
      sel.modify("move", "backward", "character");
    }
    richBlock(sel);
  }

  // the block cursor on the field that just got the focus, or after a click
  function showCursor(el, kind) {
    if (kind === "text") {
      if (el.selectionStart === el.selectionEnd) placeText(el, el.selectionStart);
    } else if (kind === "rich") {
      const sel = richSelection(el);
      if (sel.rangeCount && sel.isCollapsed) richBlock(sel);
    }
  }

  // Esc in insert mode: back to normal mode, the cursor one to the left as Vim
  function leaveInsert(el, kind) {
    if (kind === "text") {
      const s = el.value;
      const p = el.selectionStart;
      placeText(el, p > lineStart(s, p) ? p - 1 : p);
    } else if (kind === "rich") {
      const sel = richSelection(el);
      if (sel.rangeCount && !atBoundary(sel, "backward")) sel.modify("move", "backward", "character");
      if (sel.rangeCount) richBlock(sel);
    }
  }

  function redo(el, kind) {
    document.execCommand("redo");
    if (kind === "text") placeText(el, el.selectionStart);
    else if (kind === "rich") richBlock(richSelection(el));
  }

  // a key while a text field has the focus in normal mode
  function fieldKey(event, el, kind) {
    const key = event.key;
    if (key === "Escape") {
      if (vim.visual || vim.op || vim.wait || vim.count) {
        // Esc ends visual mode or a half-typed command first
        stop(event);
        swallowed.add(event.code);
        const wasVisual = vim.visual;
        vim.visual = null;
        vimReset();
        showBadge(null);
        if (wasVisual && kind === "text") placeText(el, wasVisual.head);
        else if (wasVisual && kind === "rich") richBlock(richSelection(el));
        return;
      }
      // leaves the field; the page sees Esc (to close its dialogs)
      el.blur();
      return;
    }
    if (event.ctrlKey && !event.altKey && !event.metaKey && key === "r" && kind !== "plain") {
      stop(event);
      swallowed.add(event.code);
      redo(el, kind);
      return;
    }
    if (event.ctrlKey || event.altKey || event.metaKey) return; // Ctrl+V, Ctrl+A… as usual
    let vimKeyName = key;
    if (key === "Backspace") vimKeyName = "h";
    else if (key === " ") vimKeyName = "l";
    else if (key === "Enter" && el.tagName === "TEXTAREA") vimKeyName = "j";
    else if (key.length !== 1) return; // Enter, Tab, arrows, Delete… as usual
    stop(event);
    swallowed.add(event.code);
    if (kind === "plain") {
      if ("iaIAoO".includes(key)) setInsert(true, el);
      return;
    }
    if (kind === "text") textKey(el, vimKeyName);
    else richKey(el, vimKeyName);
  }

  // focus moved: insert mode started in a field ends when the focus leaves the
  // fields; a field just focused in normal mode gets the block cursor
  function focusChanged() {
    const el = activeElement();
    const kind = fieldKind(el);
    if (insert && insertFor !== "page") {
      if (kind) insertFor = el;
      else setInsert(false);
    }
    if (!kind && vim.visual) {
      vim.visual = null;
      showBadge(insert ? "-- INSERT --" : null);
    }
    if (!insert && kind) {
      vimReset();
      showCursor(el, kind);
    }
  }
  document.addEventListener("focusin", () => setTimeout(focusChanged, 0), true);
  document.addEventListener("focusout", () => setTimeout(focusChanged, 0), true);

  // a click or an arrow key moved the cursor: the block again
  function cursorMoved() {
    const el = activeElement();
    const kind = fieldKind(el);
    if (insert || !kind || vim.visual) return;
    setTimeout(() => showCursor(el, kind), 0);
  }
  window.addEventListener("mouseup", cursorMoved, true);
  window.addEventListener("keyup", (event) => {
    if (/^(Arrow|Home$|End$|Page)/.test(event.key)) cursorMoved();
  }, true);

  // ---- text fields (gi) ----

  function focusField(el) {
    el.focus();
    if (el.tagName === "INPUT" || el.tagName === "TEXTAREA") {
      try {
        el.setSelectionRange(el.value.length, el.value.length);
      } catch {
        // email, number and date fields have no caret to place
      }
    }
  }

  const FIELDS =
    'input:not([type=hidden]), textarea, [contenteditable]:not([contenteditable="false"])';

  // the first text field in view, else the first on the page, in insert mode
  function focusFirstField() {
    const fields = deepQuery(document, FIELDS).filter(typable);
    const inView = fields.find((el) => spot(el));
    const target = inView || fields.find((el) => el.getClientRects().length);
    if (!target) {
      showNote("modal: no text field on this page");
      return;
    }
    if (!inView) target.scrollIntoView({ block: "center" });
    setInsert(true, target);
    focusField(target);
  }

  // ---- hints (f, F) ----

  const CLICKABLE = [
    "a[href]", "area[href]", "button", "input:not([type=hidden])", "select", "textarea",
    "summary", '[contenteditable]:not([contenteditable="false"])', "[onclick]",
    "[role=button]", "[role=link]", "[role=tab]", "[role=checkbox]", "[role=radio]",
    "[role=switch]", "[role=option]", "[role=menuitem]", "[role=menuitemcheckbox]",
    "[role=menuitemradio]", "[role=treeitem]", "[role=combobox]", "[role=textbox]",
    "[role=searchbox]", "[tabindex]:not([tabindex='-1'])",
  ].join(",");

  function deepElementFromPoint(x, y) {
    let el = document.elementFromPoint(x, y);
    while (el && el.shadowRoot) {
      const inner = el.shadowRoot.elementFromPoint(x, y);
      if (!inner || inner === el) break;
      el = inner;
    }
    return el;
  }

  // whether a click at x, y lands on el or inside it (not on something covering it)
  function reaches(el, x, y) {
    let node = deepElementFromPoint(x, y);
    while (node) {
      if (node === el) return true;
      node = node.parentElement || node.getRootNode().host;
    }
    return false;
  }

  // where el's label goes: the top left of its first box in view that a click
  // reaches; null when el is hidden, covered or out of view
  function spot(el) {
    const probes = [el, ...Array.from(el.children).slice(0, 4)];
    for (const probe of probes) {
      for (const rect of probe.getClientRects()) {
        const left = Math.max(rect.left, 0);
        const top = Math.max(rect.top, 0);
        const right = Math.min(rect.right, innerWidth);
        const bottom = Math.min(rect.bottom, innerHeight);
        if (right - left < 3 || bottom - top < 3) continue;
        if (reaches(el, (left + right) / 2, (top + bottom) / 2) || reaches(el, left + 1, top + 1)) {
          return { left, top };
        }
      }
    }
    return null;
  }

  // n labels of the same length from HINT_CHARS: a, s, d… up to 9, then aa, as…
  function hintLabels(n) {
    const base = HINT_CHARS.length;
    let size = 1;
    while (base ** size < n) size++;
    const out = [];
    for (let i = 0; i < n; i++) {
      let label = "";
      for (let k = 0, rest = i; k < size; k++, rest = Math.floor(rest / base)) {
        label = HINT_CHARS[rest % base] + label;
      }
      out.push(label);
    }
    return out;
  }

  let hints = null; // { host, items: [{ label, el, node }], typed, newTab }

  function showHints(newTab) {
    const found = new Map();
    for (const el of deepQuery(document, CLICKABLE)) {
      if (el.disabled || el.getAttribute("aria-disabled") === "true") continue;
      const at = spot(el);
      if (at) found.set(el, at);
    }
    // one label for a button inside a link (or a link inside a button)
    const targets = [...found].filter(([el]) => {
      const outer = el.parentElement && el.parentElement.closest("a[href], button");
      return !(outer && found.has(outer));
    });
    if (!targets.length) {
      showNote("modal: nothing to click in view");
      return;
    }
    targets.sort(([, a], [, b]) => a.top - b.top || a.left - b.left);

    const host = document.createElement("div");
    const root = host.attachShadow({ mode: "closed" });
    const style = document.createElement("style");
    // Neovim's dark palette, as mako and wmenu: text on the background, light
    // blue border; typed letters muted
    style.textContent =
      ".hint{position:fixed;z-index:2147483647;padding:0 3px;border-radius:3px;" +
      "font:bold 12px/16px monospace;text-transform:uppercase;color:#e0e2ea;" +
      "background:#14161b;box-shadow:0 0 0 1px #a6dbff;pointer-events:none}" +
      ".typed{color:#9b9ea4}";
    root.append(style);
    const names = hintLabels(targets.length);
    const items = targets.map(([el, at], i) => {
      const node = document.createElement("div");
      node.className = "hint";
      node.textContent = names[i];
      node.style.left = `${Math.min(at.left, innerWidth - 8 * names[i].length - 8)}px`;
      node.style.top = `${Math.min(at.top, innerHeight - 18)}px`;
      root.append(node);
      return { label: names[i], el, node };
    });
    document.documentElement.append(host);
    hints = { host, items, typed: "", newTab };
  }

  function hideHints() {
    if (!hints) return;
    hints.host.remove();
    hints = null;
  }

  function filterHints() {
    const typed = hints.typed;
    for (const item of hints.items) {
      const shown = item.label.startsWith(typed);
      item.node.hidden = !shown;
      if (!shown) continue;
      const done = document.createElement("span");
      done.className = "typed";
      done.textContent = typed;
      item.node.replaceChildren(done, item.label.slice(typed.length));
    }
  }

  function click(el) {
    const rect = el.getBoundingClientRect();
    const init = {
      bubbles: true, cancelable: true, composed: true, view: window,
      clientX: rect.left + rect.width / 2, clientY: rect.top + rect.height / 2,
      button: 0, pointerType: "mouse", isPrimary: true,
    };
    el.dispatchEvent(new PointerEvent("pointerover", init));
    el.dispatchEvent(new MouseEvent("mouseover", init));
    el.dispatchEvent(new PointerEvent("pointerdown", { ...init, buttons: 1 }));
    el.dispatchEvent(new MouseEvent("mousedown", { ...init, buttons: 1 }));
    if (typeof el.focus === "function") el.focus({ preventScroll: true });
    el.dispatchEvent(new PointerEvent("pointerup", init));
    el.dispatchEvent(new MouseEvent("mouseup", init));
    el.dispatchEvent(new MouseEvent("click", init));
  }

  function follow(el, newTab) {
    if (typable(el)) {
      focusField(el);
      return;
    }
    if (el.tagName === "SELECT") {
      el.focus();
      try {
        el.showPicker();
      } catch {
        // the list stays closed; arrow keys still change it
      }
      return;
    }
    const link = el.closest("a[href]");
    if (newTab && link && /^https?:/i.test(link.href)) {
      openTab(link.href);
      return;
    }
    click(el);
  }

  function hintKey(event) {
    const key = event.key;
    if (key === "Escape") {
      hideHints();
      return;
    }
    if (key === "Backspace") {
      if (!hints.typed) {
        hideHints();
        return;
      }
      hints.typed = hints.typed.slice(0, -1);
      filterHints();
      return;
    }
    const char = key.length === 1 ? key.toLowerCase() : "";
    if (!char || !HINT_CHARS.includes(char)) return;
    const typed = hints.typed + char;
    if (!hints.items.some((item) => item.label.startsWith(typed))) return; // a typo
    const exact = hints.items.find((item) => item.label === typed);
    if (exact) {
      const newTab = hints.newTab;
      hideHints();
      follow(exact.el, newTab);
      return;
    }
    hints.typed = typed;
    filterHints();
  }

  // labels sit where things were: gone once the page moves
  window.addEventListener("scroll", hideHints, { passive: true });
  window.addEventListener("resize", hideHints);
  window.addEventListener("mousedown", hideHints, true);

  // ---- normal mode ----

  function clearPending() {
    pending = "";
    clearTimeout(pendingTimer);
  }

  // the normal-mode action for a key, or null to let the page have it
  function action(event) {
    const key = event.key;
    if (event.ctrlKey && !event.altKey && !event.metaKey) {
      if (key === "d") return () => scroll(innerHeight / 2);
      if (key === "u") return () => scroll(-innerHeight / 2);
      return null;
    }
    if (event.ctrlKey || event.altKey || event.metaKey) return null;
    if (pending === "g") {
      clearPending();
      if (key === "g") return () => scroller().scrollTo({ top: 0, behavior: "instant" });
      if (key === "i") return () => focusFirstField();
      return null;
    }
    if (key === "g") {
      return () => {
        pending = "g";
        pendingTimer = setTimeout(clearPending, SEQUENCE_MS);
      };
    }
    if (key === "G") {
      return () => {
        const el = scroller();
        el.scrollTo({ top: el.scrollHeight, behavior: "instant" });
      };
    }
    if (key === "j") return () => scroll(LINE);
    if (key === "k") return () => scroll(-LINE);
    if (key === "i") return () => setInsert(true);
    if (key === "f") return () => showHints(false);
    if (key === "F") return () => showHints(true);
    if (Object.hasOwn(COMMANDS, key)) {
      // no auto-repeat: holding d mustn't close a row of tabs
      if (event.repeat) return () => {};
      return () => run(COMMANDS[key]);
    }
    return null;
  }

  function stop(event) {
    event.preventDefault();
    event.stopImmediatePropagation();
  }

  window.addEventListener(
    "keydown",
    (event) => {
      if (event.isComposing) return;
      if (hints) {
        // a chord (Ctrl+L…) drops the labels and goes on as usual
        if (event.ctrlKey || event.altKey || event.metaKey) {
          hideHints();
          return;
        }
        stop(event);
        swallowed.add(event.code);
        hintKey(event);
        return;
      }
      const el = activeElement();
      const kind = fieldKind(el);
      const chord = event.ctrlKey || event.altKey || event.metaKey;
      if (insert) {
        if (event.key !== "Escape" || chord) return;
        // Esc: in a field, back to its normal mode (the page doesn't see it);
        // elsewhere the page sees it (to close its dialogs)
        setInsert(false);
        if (kind) {
          stop(event);
          swallowed.add(event.code);
          vimReset();
          leaveInsert(el, kind);
        }
        return;
      }
      if (kind) {
        fieldKey(event, el, kind);
        return;
      }
      if (event.key === "Escape") {
        // Esc still reaches the page (to close its dialogs); it leaves a
        // drop-down list, not a code editor (which may have a Vim mode of its own)
        clearPending();
        if (editable(el) && !codeEditor(el)) el.blur();
        return;
      }
      if (editable(el)) return;
      const act = action(event);
      if (!act) return;
      stop(event);
      swallowed.add(event.code);
      act();
    },
    true,
  );

  for (const type of ["keypress", "keyup"]) {
    window.addEventListener(
      type,
      (event) => {
        if (!swallowed.has(event.code)) return;
        stop(event);
        if (type === "keyup") swallowed.delete(event.code);
      },
      true,
    );
  }
})();
