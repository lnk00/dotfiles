--!strict
-- Show/hide files (Ctrl+Shift+E) gives the tree the keyboard: hidden, it opens
-- focused; open but not focused, it takes the focus; focused, it hides. That is
-- Tern's own focus_files, but for a folder's first time, when the tree opens
-- before it has rows and the focus stays in the block: then it is asked again.
--
-- An override rather than a key in settings.json, as every way to run Show/hide
-- files is meant.

-- plugins can't ask where the focus is; Select all is off in the tree
local function in_block(cx): boolean
	return cx.actions:describe("select_all").available
end

tern.override("files", function(cx)
	local opening = in_block(cx)
	cx:command("focus_files")
	if opening then
		tern.sleep(100):next(function(_, _, cx)
			if cx and in_block(cx) then
				cx:command("focus_files")
			end
		end)
	end
	return true
end)
