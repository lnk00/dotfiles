-- Space w/q/x and Space e. Space f/t are in api.lua

-- Space w/q/x: :w, :q, :wq. Not Space wq: when a binding starts a longer one,
-- vis waits for the next key, with no timeout, so Space w would only write on
-- the key after it. vis's own ZZ (:wq) and ZQ (:q!) still work
vis:map(vis.modes.NORMAL, " w", function() vis:command("w") end, "write the file (:w)")
vis:map(vis.modes.NORMAL, " q", function() vis:command("q") end, "close the window (:q)")
vis:map(vis.modes.NORMAL, " x", function() vis:command("wq") end, "write the file and close the window (:wq)")

-- Space e: pick a file of the project with fzy, edit it in this window.
-- The project is the git repository of the current file, or of vis's
-- directory: its files and dotfiles, less what .gitignore hides. Outside a
-- repository: that directory and what is under it, without dotfiles
local pick = [[
if root=$(git rev-parse --show-toplevel 2>/dev/null); then
	set -- --hidden -g '!.git/'
else
	root=$PWD
	set --
fi
cd "$root" || exit 1
rows=$(stty size </dev/tty 2>/dev/null | cut -d' ' -f1)
file=$(rg --files --sort path "$@" | fzy -l $((${rows:-24} - 2)) -p 'file> ') || exit 1
printf '%s/%s\n' "$root" "$file"
]]

local quote = require('quote')

local function edit()
	local win = vis.win
	-- :e would refuse after the pick
	if win and win.file.modified then
		vis:info("No write since last change: Space w first")
		return
	end
	local cmd = pick
	local path = win and win.file.path
	if path then
		cmd = "cd " .. quote.shell(path:match("^(.*/)")) .. " || exit 1\n" .. pick
	end
	-- fullscreen: fzy draws on /dev/tty, stdout comes back here
	local status, out, err = vis:pipe(cmd, true)
	if status ~= 0 or not out then
		-- Escape in fzy exits 1 with no message
		if err and err ~= "" then
			vis:info((err:gsub("\n+$", "")))
		end
		return
	end
	vis:command("e " .. quote.path((out:gsub("\n$", ""))))
end

vis:map(vis.modes.NORMAL, " e", edit, "pick a file of the project with fzy, edit it")
