--!strict
-- Show/hide files (Ctrl+Shift+E) gives the tree the keyboard: hidden, it opens
-- focused; open but not focused, it takes the focus; focused, it hides. That is
-- Tern's own focus_files, but for a folder's first time, when the tree opens
-- before it has rows and the focus stays in the block: then it is asked again.
--
-- An override rather than a key in settings.json, as every way to run Show/hide
-- files is meant.

-- Folder blocks open as a list: Tern always starts them as a grid, with no
-- setting for it. Only new blocks: a restored one doesn't fire pane_created, so
-- it keeps the view it was left in.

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

tern.on("pane_created", function(ev, cx)
	local pane = cx.session:pane(ev.pane)
	-- `explorer mode` takes no pane, only the focused block
	if not pane or pane.kind ~= "files" or cx.session:focused() ~= ev.pane then
		return
	end
	-- ctl finds the window by TERN_WINDOW_KEY, which Tern sets, and the daemon
	-- by its socket, which it leaves empty outside panes
	local socket = (tern.getenv("XDG_RUNTIME_DIR") or "") .. "/tern/daemon.sock"
	tern.process.run({ "tern", "ctl", "explorer", "mode", "list" }, {
		env = { TERN_PANE_SOCKET = socket },
		timeout_ms = 5000,
	}, function(result)
		if result.status ~= 0 then
			tern.log.warn("folder block left as a grid: " .. result.stdout .. result.stderr)
		end
	end)
end)
