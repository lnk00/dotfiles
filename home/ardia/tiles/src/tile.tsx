// One unpinned tab of the top strip, drawn as Ardia draws a Minimalism pinned
// tile (crates/ardia-ui/src/sidebar/tab_strip.rs, pinned_dock and
// dock_face_glyph), but square: a box with a hairline edge, the current tab filled
// inside it, the title in the tiles' quiet grey, medium, 12 px.
//
// Click switches to the tab; the × shown on hover closes it. Ardia's own face
// is replaced, so its drag, × and tab menu are not here.
import { activate, close } from "ardia/tabs";
import { isDark } from "ardia/theme";
import { shared } from "./shared";

// Ardia's colour roles (ardia-theme tokens.rs, tokens/sidebar_roles.rs):
// box = pinnedResting, edge = pinnedRestingStroke, fill = pinnedSelectedFill,
// text = textTab × quietText, textActive = textTab × quietActiveText.
const DARK = {
  box: "rgba(255,255,255,0.1)",
  edge: "rgba(255,255,255,0.14)",
  fill: "rgba(255,255,255,0.25)",
  text: "rgba(255,255,255,0.41)",
  textActive: "rgba(255,255,255,0.72)",
};
const LIGHT = {
  box: "rgba(0,0,0,0.06)",
  edge: "rgba(0,0,0,0.2)",
  fill: "rgba(255,255,255,0.7)",
  text: "rgba(0,0,0,0.31)",
  textActive: "rgba(0,0,0,0.61)",
};

export default function Tile(props, cx) {
  const store = shared();
  const id = props.tabId;
  const [, redraw] = cx.useState(0);
  const [hovered, setHovered] = cx.useState(false);
  const closing = cx.useRef(false);
  store.views.set(id, () => redraw((n) => n + 1));

  const tab = store.tabs.get(id) ?? { title: "", active: false };
  const c = isDark() ? DARK : LIGHT;
  const ink = tab.active ? c.textActive : c.text;

  // The strip gives each tab a 42 px high cell; the box is 32 px high, 5 px
  // down; the fill is inset 2 px, 27 px high (strip_layout.rs). Square corners.
  return (
    <div
      class="relative w-full h-full cursor-default"
      onHover={(event) => setHovered(event.hovered)}
      onClick={() => {
        if (closing.current) {
          closing.current = false;
          return;
        }
        activate(id).catch(() => {});
      }}
    >
      <div class={`absolute left-0 right-0 top-[5px] h-[32px] bg-[${c.box}] border-[0.5px] border-[${c.edge}]`}>
        {tab.active ? (
          <div class={`absolute left-[2px] right-[2px] top-[2px] h-[27px] bg-[${c.fill}]`} />
        ) : null}
        <div class="absolute inset-0 flex flex-row items-center justify-center px-[20px]">
          <div class={`min-w-0 truncate text-[12px] font-medium text-[${ink}]`}>{tab.title}</div>
        </div>
        {hovered ? (
          <div
            class={`absolute right-[6px] top-[8px] size-[16px] flex items-center justify-center text-[12px] text-[${ink}] cursor-pointer`}
            onClick={() => {
              closing.current = true;
              close(id).catch(() => {});
            }}
          >
            ×
          </div>
        ) : null}
      </div>
    </div>
  );
}
