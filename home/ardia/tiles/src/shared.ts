// What main.ts knows about each tab, read by every tile view. Main and views run
// in the plugin's one VM, so globalThis holds one copy for both.
//   tabs:  tab id -> { title, active }
//   views: tab id -> redraw function of the view drawing that tab
export function shared() {
  const holder = globalThis as any;
  if (!holder.__titleTiles) holder.__titleTiles = { tabs: new Map(), views: new Map() };
  return holder.__titleTiles;
}
