-- Space w/q/x, Space e, Space g and :grep. Space f/t are in api.lua

-- Space w/q/x: :w, :q, :wq. Not Space wq: when a binding starts a longer one,
-- vis waits for the next key, with no timeout, so Space w would only write on
-- the key after it. vis's own ZZ (:wq) and ZQ (:q!) still work
vis:map(vis.modes.NORMAL, " w", function() vis:command("w") end, "write the file (:w)")
vis:map(vis.modes.NORMAL, " q", function() vis:command("q") end, "close the window (:q)")
vis:map(vis.modes.NORMAL, " x", function() vis:command("wq") end, "write the file and close the window (:wq)")

local quote = require('quote')

-- The project is the git repository of the current file, or of vis's
-- directory: its files and dotfiles, less what .gitignore hides. Outside a
-- repository: that directory and what is under it, without dotfiles. This
-- goes to its root, sets $root, rg's file options in "$@" and fzy's $rows
local project = [[
if root=$(git rev-parse --show-toplevel 2>/dev/null); then
	set -- --hidden -g '!.git/'
else
	root=$PWD
	set --
fi
cd "$root" || exit 1
rows=$(stty size </dev/tty 2>/dev/null | cut -d' ' -f1)
rows=$((${rows:-24} - 2))
]]

-- a shell snippet run in the project of the current file
local function in_project(snippet)
	local cmd = project .. snippet
	local path = vis.win and vis.win.file.path
	if path then
		cmd = "cd " .. quote.shell(path:match("^(.*/)")) .. " || exit 1\n" .. cmd
	end
	return cmd
end

-- run it fullscreen: fzy draws on /dev/tty, stdout comes back here. Its
-- output less the last newline, or nil
local function run(cmd)
	local status, out, err = vis:pipe(cmd, true)
	if status ~= 0 or not out then
		-- Escape in fzy exits 1 with no message. One status line: rg's regex
		-- errors take several
		if err and err ~= "" then
			vis:info((err:gsub("\n+$", ""):gsub("\n%s*", " ")))
		end
		return nil
	end
	return (out:gsub("\n$", ""))
end

-- Space e: pick a file of the project with fzy, edit it in this window
local pick = [[
file=$(rg --files --sort path "$@" | fzy -l "$rows" -p 'file> ') || exit 1
printf '%s/%s\n' "$root" "$file"
]]

local function edit()
	-- :e would refuse after the pick
	if vis.win and vis.win.file.modified then
		vis:info("No write since last change: Space w first")
		return
	end
	local path = run(in_project(pick))
	if path then
		vis:command("e " .. quote.path(path))
	end
end

vis:map(vis.modes.NORMAL, " e", edit, "pick a file of the project with fzy, edit it")

-- :grep PATTERN and Space g: search the project with rg (regex, smart case),
-- pick a match with fzy, read it in a new window. :q comes back. One match
-- opens without fzy. Lines are PATH:LINE:COLUMN: TEXT, the text trimmed and
-- cut at 300 columns (minified files). rg reads stdin without a path, and
-- vis:pipe gives it /dev/null: hence the . and the ./ to strip
local search = [[
tmp=$(mktemp) || exit 1
trap 'rm -f "$tmp"' EXIT
rg --line-number --column --no-heading --color never --smart-case --trim \
	--max-columns 300 --max-columns-preview --sort path "$@" -e "$pat" . >"$tmp"
status=$?
# rg exits 2 on any error, even with matches (an unreadable file): keep them
if [ ! -s "$tmp" ]; then
	[ "$status" -eq 1 ] && printf 'grep: no match: %s\n' "$pat" >&2
	exit 1
fi
sed -i -E 's|^\./||; s|^([^:]*:[0-9]+:[0-9]+:)|\1 |' "$tmp"
if [ "$(wc -l <"$tmp")" -eq 1 ]; then
	match=$(cat "$tmp")
else
	match=$(fzy -l "$rows" -p 'grep> ' <"$tmp") || exit 1
fi
printf '%s/%s\n' "$root" "$match"
]]

local function grep(pat)
	if pat == "" then
		vis:info("grep: no pattern")
		return
	end
	local out = run(in_project("pat=" .. quote.shell(pat) .. "\n" .. search))
	if not out then
		return
	end
	local path, line, col = out:match("^(.-):(%d+):(%d+):")
	if not path or not vis:command("open " .. quote.path(path)) then
		return
	end
	-- rg's column counts bytes
	local sel = vis.win.selection
	sel:to(tonumber(line), 1)
	sel.pos = sel.pos + tonumber(col) - 1
	vis:feedkeys("zz")
end

-- the words are joined by one space: :grep foo bar finds "foo bar", quote
-- for more (:grep "a  b")
vis:command_register("grep", function(argv)
	grep(table.concat(argv, " "))
	return true
end, "grep PATTERN: search the project with rg, pick a match with fzy")

vis:map(vis.modes.NORMAL, " g", ":grep ", "search the project: :grep PATTERN")
