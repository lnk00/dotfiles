-- vis's stock visrc.lua (share/vis/visrc.lua) with a few options set, and the
-- Space keys. The pickers are vis's own vis-open and vis-menu: Lua only opens
-- a FILE:LINE, the one thing vis's commands can't do

-- load standard vis module, providing parts of the Lua API
require('vis')

-- extensions vis does not map to a lexer (.zon is Zig syntax)
vis.ftdetect.extensions.odin = 'odin'
vis.ftdetect.extensions.zon = 'zig'

vis.events.subscribe(vis.events.INIT, function()
	vis:command('set theme github')
	vis:command('set autoindent on')
	vis:command('set ignorecase on')
end)

vis.events.subscribe(vis.events.WIN_OPEN, function(win) -- luacheck: no unused args
	vis:command('set numbers on')
	-- no ~ on the lines after the end of the file
	vis:command('set showeof off')
	vis:command('set tabwidth 4')
end)

local function map(keys, action, help)
	vis:map(vis.modes.NORMAL, keys, action, help)
end

-- Space w/q/x: :w, :q, :wq. Not Space wq: when a binding starts a longer one,
-- vis waits for the next key, with no timeout, so Space w would only write on
-- the key after it. vis's own ZZ (:wq) and ZQ (:q!) still work
map(' w', ':w<Enter>', 'write the file (:w)')
map(' q', ':q<Enter>', 'close the window (:q)')
map(' x', ':wq<Enter>', 'write the file and close the window (:wq)')

-- Space e: :e gives a name with * ? [ { $ to the shell through vis-open, which
-- shows what it expands to in vis-menu (VIS_OPEN_LINES high, default.nix).
-- Here: the files under vis's directory, dotfiles in, .gitignore'd ones out
map(' e', [[:e "$(rg --files --hidden --sort path -g !.git/)"<Enter>]],
	'pick a file under the directory with vis-menu, edit it')

-- a word for sh
local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- run cmd on the terminal (vis-menu, fzy), then read the FILE:LINE it prints
-- (anything after is ignored) in a new window: :q comes back. :open gives a
-- name with * ? [ { $ to the shell too: quote it for that shell, or SvelteKit's
-- src/routes/(app)/[id]/+page.svelte is a syntax error
local function jump(cmd)
	local status, out = vis:pipe(cmd, true)
	local path, line = (out or ''):match('^(.-):(%d+)')
	if status ~= 0 or not path then
		return
	end
	if path:find('[%*%?%[{%$]') then
		path = sh(path)
	end
	if vis:command('open "' .. path:gsub('[\\"]', '\\%0') .. '"') then
		vis.win.selection:to(tonumber(line), 1)
	end
end

-- :grep PATTERN and Space g: rg (regex, smart case) under vis's directory, a
-- match picked with vis-menu. The words are joined by one space: :grep foo bar
-- finds "foo bar", quote for more (:grep "a  b")
vis:command_register('grep', function(argv)
	jump('rg --vimgrep --smart-case --hidden --sort path -g !.git/ -e '
		.. sh(table.concat(argv, ' ')) .. ' | vis-menu -b -l 20 -p grep')
	return true
end, 'grep PATTERN: search with rg, pick a match with vis-menu')
map(' g', ':grep ', 'search: :grep PATTERN')

-- Space f/t: the api script (home/api.nix) on the current file: its procs and
-- functions, or types, then its package, project and standard library
local function api(kind)
	local path = vis.win and vis.win.file.path
	jump('api ' .. kind .. ' ' .. (path and sh(path) or ''))
end
map(' f', function() api('-f') end, 'api: procs and functions: file, package, project, std')
map(' t', function() api('-t') end, 'api: types: file, package, project, std')
