-- Space b and :recent: the files opened in vis lately (in any vis, newest
-- first) that are under vis's working directory, picked with fzy and opened
-- in the current window, as with Space f (plugins/fzy-open). It stands in for
-- helix's buffer picker: vis has no hidden buffers, since :e and Space f swap
-- the file in the window. The file in the current window and files gone since
-- are left out, so Space b then Enter goes back to the file before.
-- Every file vis opens goes to the top of ~/.local/state/vis/recent (absolute
-- paths, the last 500), but git's (.git/COMMIT_EDITMSG ...) and st's
-- scrollback. home/vis.nix installs this as ~/.config/vis/plugins/recent.lua

local fzy = require('plugins/fzy-open')

local dir = (os.getenv('XDG_STATE_HOME') or (os.getenv('HOME') .. '/.local/state')) .. '/vis'
local store = dir .. '/recent'
local max = 500

local function load()
	local list = {}
	local f = io.open(store)
	if f then
		for path in f:lines() do
			list[#list + 1] = path
		end
		f:close()
	end
	return list
end

local function remember(path)
	if path:find('/%.git/') or path:find('%.scrollback$') then
		return
	end
	local list = { path }
	for _, p in ipairs(load()) do
		if p ~= path and #list < max then
			list[#list + 1] = p
		end
	end
	-- written aside, then renamed over the list: another vis reading it sees
	-- the old list or the new one, never half of one
	local tmp = store .. '.' .. math.random(1 << 30)
	local f = io.open(tmp, 'w')
	if not f then
		os.execute("mkdir -p '" .. dir:gsub("'", "'\\''") .. "'")
		f = io.open(tmp, 'w')
		if not f then
			return
		end
	end
	f:write(table.concat(list, '\n'), '\n')
	f:close()
	os.rename(tmp, store)
end

vis.events.subscribe(vis.events.FILE_OPEN, function(file)
	if file.path then
		remember(file.path)
	end
end)

local function pick()
	-- vis resolves symlinks in file paths, so the directory is compared as
	-- pwd -P prints it
	local status, out = vis:pipe('pwd -P')
	if status ~= 0 or not out then
		return
	end
	local prefix = out:gsub('\n$', '') .. '/'
	local current = vis.win and vis.win.file and vis.win.file.path
	local choices = {}
	for _, path in ipairs(load()) do
		if path ~= current and path:sub(1, #prefix) == prefix then
			local f = io.open(path)
			if f then
				f:close()
				choices[#choices + 1] = path:sub(#prefix + 1)
			end
		end
	end
	if #choices == 0 then
		vis:info('no recent files under ' .. prefix)
		return
	end
	fzy.open(nil, table.concat(choices, '\n') .. '\n')
end

vis:command_register('recent', function()
	pick()
	return true
end, 'Open a recent file picked with fzy')

vis:map(vis.modes.NORMAL, ' b', pick, 'Open a recent file picked with fzy')
