// Modal keys, qutebrowser style. Runs in every http(s) page, in the page script's
// own (isolated) world, before the page's scripts, so its key listener comes first.
//
// Normal mode: the keys below act and the page never sees them.
// Insert mode: every key goes to the page. It starts by itself while a text field
// has the focus (gi focuses the first one), or with i (a badge shows it); Esc
// leaves it (and the field).
// Hints: f puts a label on everything clickable in view, typing one clicks it;
// F opens a link in a new background tab instead. Esc or Backspace to step back.
// yy copies the page's address (Ardia's own Copy URL, with its toast).
// Keys with Ctrl, Alt or Super pass through, except Ctrl+d / Ctrl+u.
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
  const SEQUENCE_MS = 1000; // time for the second key of gg, gi and yy
  const HINT_CHARS = "asdfghjkl"; // qutebrowser's hints.chars

  let insert = false; // insert mode by i, until Esc
  let pending = ""; // the first key of gg, gi or yy, until the second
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

  // the badge for insert mode by i; badge and note in the colours of pearl
  // (Tern's theme) as mako: text on the background, a green (badge) or red
  // (note) border
  let badge = null;
  function showBadge(on) {
    if (on && !badge) {
      badge = document.createElement("div");
      const root = badge.attachShadow({ mode: "closed" });
      const label = document.createElement("div");
      label.textContent = "-- INSERT --";
      label.style.cssText =
        "position:fixed;left:8px;bottom:8px;z-index:2147483647;padding:2px 8px;" +
        "font:12px monospace;color:#28242c;background:#f9f9fc;border-radius:4px;" +
        "box-shadow:0 0 0 1px #567556;pointer-events:none";
      root.append(label);
      document.documentElement.append(badge);
    } else if (!on && badge) {
      badge.remove();
      badge = null;
    }
  }

  function setInsert(on) {
    insert = on;
    showBadge(on);
  }

  // a red note for 3 s at the bottom left, when something can't be done
  let note = null;
  let noteTimer = 0;
  function showNote(text) {
    if (!note) {
      note = document.createElement("div");
      const root = note.attachShadow({ mode: "closed" });
      const label = document.createElement("div");
      label.style.cssText =
        "position:fixed;left:8px;bottom:32px;z-index:2147483647;padding:2px 8px;" +
        "font:12px monospace;color:#28242c;background:#f9f9fc;border-radius:4px;" +
        "box-shadow:0 0 0 1px #9c5c5c;pointer-events:none";
      root.append(label);
      note.label = label;
      document.documentElement.append(note);
    }
    note.label.textContent = text;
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

  // the first text field in view, else the first on the page
  function focusFirstField() {
    const fields = deepQuery(document, FIELDS).filter(typable);
    const inView = fields.find((el) => spot(el));
    const target = inView || fields.find((el) => el.getClientRects().length);
    if (!target) {
      showNote("modal: no text field on this page");
      return;
    }
    if (!inView) target.scrollIntoView({ block: "center" });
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
    // the colours of pearl, as mako and wmenu: text on the background, blue
    // border; typed letters muted
    style.textContent =
      ".hint{position:fixed;z-index:2147483647;padding:0 3px;border-radius:3px;" +
      "font:bold 12px/16px monospace;text-transform:uppercase;color:#28242c;" +
      "background:#f9f9fc;box-shadow:0 0 0 1px #5e6e8d;pointer-events:none}" +
      ".typed{color:#a09ca8}";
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
    hints = { host, items, typed: "", newTab, width: innerWidth, height: innerHeight };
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

  // labels sit where things were: gone once you scroll or click, or the window
  // changes size. Not on scrolls the page makes by itself: while it loads, the
  // browser shifts it to keep the view still, and that would close them
  window.addEventListener("wheel", hideHints, { passive: true, capture: true });
  window.addEventListener("touchmove", hideHints, { passive: true, capture: true });
  window.addEventListener("mousedown", hideHints, true);
  window.addEventListener("resize", () => {
    if (hints && (innerWidth !== hints.width || innerHeight !== hints.height)) hideHints();
  });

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
    if (pending) {
      const first = pending;
      clearPending();
      if (first === "g" && key === "g") {
        return () => scroller().scrollTo({ top: 0, behavior: "instant" });
      }
      if (first === "g" && key === "i") return () => focusFirstField();
      if (first === "y" && key === "y") return () => run("copyUrl");
      return null;
    }
    if (key === "g" || key === "y") {
      return () => {
        pending = key;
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
      if (event.key === "Escape") {
        // leave insert mode; Esc still reaches the page (to close its dialogs)
        clearPending();
        if (insert) setInsert(false);
        if (editable(el)) el.blur();
        return;
      }
      if (insert || editable(el)) return;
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
