-- Space f and :fzy: pick a file under vis's working directory with fzy and
-- open it in the current window (for a split: :split, then Space f). ripgrep
-- lists the files: dotfiles too, but neither .git nor what .gitignore ignores.
-- fzy takes the whole screen, cleared first; vis repaints itself after. Esc,
-- or a query that matches no file, opens nothing. home/vis.nix installs this
-- as ~/.config/vis/plugins/fzy-open.lua; plugins/recent (Space b) opens its
-- pick with open() too

local M = {}

local clear = "printf '\\033[H\\033[2J' > /dev/tty"

-- fzy over the output of the shell command list, or over choices (a string,
-- a file per line) when given; the file picked opens in the current window
function M.open(list, choices)
	local status, out, err
	if choices then
		status, out, err = vis:pipe(choices, clear .. '; fzy -l 1000')
	else
		status, out, err = vis:pipe(clear .. '; ' .. list .. ' | fzy -l 1000')
	end
	if status ~= 0 then
		if err and err ~= '' then
			vis:info('fzy: ' .. err:gsub('\n.*', ''))
		end
		return
	end
	local file = (out or ''):gsub('\n$', '')
	if file == '' then
		return
	end
	local f = io.open(file)
	if not f then
		vis:info('fzy: no file ' .. file)
		return
	end
	f:close()
	-- vis takes a quoted argument up to the next same quote
	local q = file:find("'") and '"' or "'"
	vis:command('e ' .. q .. file .. q)
end

local function pick()
	M.open("rg --files --hidden --glob '!.git'")
end

vis:command_register('fzy', function()
	pick()
	return true
end, 'Open a file picked with fzy')

vis:map(vis.modes.NORMAL, ' f', pick, 'Open a file picked with fzy')

return M
