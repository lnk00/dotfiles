--!strict
-- Tern paints the line cursor of a diff over the row's text, in --row-cur, which
-- pearl has opaque: a see-through tint instead, of the text's color as pearl's
-- accent would turn an added line red. The outline is Tern's. The .gb makes the
-- rule outweigh Tern's own
tern.css("cursor", [[
.gb .gb-surface .kd-r.kc::after {
	background: rgb(from var(--t1) r g b / 7%);
}
]])
