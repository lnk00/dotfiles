// Draws every unpinned tab of the top strip the way Minimalism draws the pinned
// tiles, with the title in place of the letter (the face is src/tile.tsx).
//
// One tabStrip.tab replacement per tab, keyed by its id: an unkeyed one would
// replace the pinned tiles too. Tabs in a split keep Ardia's own face. Any tab
// event re-reads the tab list (it is synchronous and short).
//
// Also wraps the whole strip (src/strip.tsx) to move it 10 px left. Registered
// here rather than in plugin.json: a manifest change means approving the plugin
// again.
import { registerSlot, unregister } from "ardia/chrome";
import { activeChanged, closed, list, opened, updated } from "ardia/tabs";
import { changed } from "ardia/theme";
import { shared } from "./shared";

const store = shared();
const handles = new Map<string, Promise<unknown>>();
let queued = false;

function sync() {
  queued = false;
  const seen = new Set<string>();
  for (const tab of list()) {
    if (tab.pinned || tab.splitId) continue;
    seen.add(tab.id);
    const next = { title: tab.title || tab.url, active: tab.active };
    const before = store.tabs.get(tab.id);
    store.tabs.set(tab.id, next);
    if (!handles.has(tab.id)) {
      handles.set(
        tab.id,
        registerSlot({
          slot: "tabStrip.tab",
          key: tab.id,
          mode: "replace",
          view: "src/tile.tsx",
          props: { tabId: tab.id },
        }).catch(() => null),
      );
    } else if (!before || before.title !== next.title || before.active !== next.active) {
      store.views.get(tab.id)?.();
    }
  }
  for (const [id, handle] of handles) {
    if (seen.has(id)) continue;
    handles.delete(id);
    store.tabs.delete(id);
    store.views.delete(id);
    handle.then((h) => (h ? unregister(h) : null)).catch(() => {});
  }
}

function later() {
  if (queued) return;
  queued = true;
  Promise.resolve().then(sync);
}

opened.on(later);
updated.on(later);
closed.on(later);
activeChanged.on(later);
changed.on(() => {
  for (const redraw of store.views.values()) redraw();
});
registerSlot({ slot: "tabStrip.root", mode: "wrap", view: "src/strip.tsx" }).catch(() => {});
sync();
