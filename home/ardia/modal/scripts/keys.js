// Modal keys, qutebrowser style. Runs in every http(s) page, in the page script's
// own (isolated) world, before the page's scripts, so its key listener comes first.
//
// Normal mode: the keys below act and the page never sees them.
// Insert mode: every key goes to the page. It starts by itself while a text field
// has the focus, or with i (a badge shows it); Esc leaves it (and the field).
// Keys with Ctrl, Alt or Super pass through, except Ctrl+d / Ctrl+u.
(() => {
  if (window.top !== window) return;
  const bridge = globalThis.ardiaPluginBridge;

  // keys that run an Ardia command, through the plugin (main.js)
  const COMMANDS = {
    o: "focusCommandBar", // the command bar, for this tab
    O: "newTab", // a new tab (its page or the command bar: Settings › Tabs)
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
  const SEQUENCE_MS = 1000; // time for the second g of gg

  let insert = false; // insert mode by i, until Esc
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

  function editable(el) {
    if (!el) return false;
    if (el.isContentEditable) return true;
    if (el.tagName === "TEXTAREA" || el.tagName === "SELECT") return true;
    return el.tagName === "INPUT" && TEXT_TYPES.has(el.type);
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

  // the badge for insert mode by i
  let badge = null;
  function showBadge(on) {
    if (on && !badge) {
      badge = document.createElement("div");
      const root = badge.attachShadow({ mode: "closed" });
      const label = document.createElement("div");
      label.textContent = "-- INSERT --";
      label.style.cssText =
        "position:fixed;left:8px;bottom:8px;z-index:2147483647;padding:2px 8px;" +
        "font:12px monospace;color:#14161b;background:#b3f6c0;border-radius:4px;" +
        "pointer-events:none";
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

  // a red note for 3 s at the bottom left, when an Ardia command fails
  let note = null;
  let noteTimer = 0;
  function showNote(text) {
    if (!note) {
      note = document.createElement("div");
      const root = note.attachShadow({ mode: "closed" });
      const label = document.createElement("div");
      label.style.cssText =
        "position:fixed;left:8px;bottom:32px;z-index:2147483647;padding:2px 8px;" +
        "font:12px monospace;color:#14161b;background:#ffc0b9;border-radius:4px;" +
        "pointer-events:none";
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

  // asks the plugin (main.js) to run an Ardia command; says so when it can't
  const ANSWER_MS = 2000;
  function run(command) {
    if (!bridge) {
      showNote("modal: no plugin bridge in this page");
      return;
    }
    let answered = false;
    const timer = setTimeout(() => {
      if (!answered) showNote(`modal: no answer from the plugin (${command})`);
    }, ANSWER_MS);
    const settle = (problem) => {
      answered = true;
      clearTimeout(timer);
      if (problem) showNote(`modal: ${command}: ${problem}`);
    };
    bridge.request("run", { command }).then(
      (answer) => settle(answer && answer.error),
      (error) => settle(String((error && error.message) || error)),
    );
  }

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
