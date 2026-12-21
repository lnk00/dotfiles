// Ardia's own tab strip, moved 10 px left, so the pinned tiles sit as far from
// the left edge as from the top and bottom (5 px).
//
// Ardia 0.2.52 starts the strip's first item 15 px in on Linux (tab_strip.rs
// strip_tabs_left: FLARE, room for the curve under the selected tab, which
// Minimalism doesn't draw) and puts items 5 px from the top (strip_layout.rs
// ITEM_TOP). No setting changes either. The 10 px cut off on the left is that
// empty room.
import { NativeSlot } from "ardia/widgets";

export default function Strip() {
  return (
    <div class="relative size-full overflow-hidden">
      <div class="absolute top-0 bottom-0 -left-[10px] right-0">
        <NativeSlot />
      </div>
    </div>
  );
}
