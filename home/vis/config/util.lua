-- shared by api.lua (Space f/t, :api) and project.lua (Space e/g, :grep)
local M = {}

-- a word for sh
function M.shell(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- a path as :e and :open read it. They take a name with * ? [ { $ for a glob
-- and give it to the shell (vis-open): quote it for that shell, or SvelteKit's
-- src/routes/(app)/[id]/+page.svelte is a syntax error
function M.path(path)
	if path:find("[%*%?%[{%$]") then
		path = M.shell(path)
	end
	return '"' .. path:gsub('[\\"]', "\\%0") .. '"'
end

-- run a shell command fullscreen: fzy draws on /dev/tty, stdout comes back
-- here. Its output less the last newline, or nil
function M.run(cmd)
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

-- read path in a new window (:q comes back), the cursor on line and, if
-- given, on col (a byte column, as rg counts), then scroll with scroll ("zz"
-- or "zt")
function M.open(path, line, col, scroll)
	if not vis:command("open " .. M.path(path)) then
		return
	end
	local sel = vis.win.selection
	sel:to(tonumber(line), 1)
	if col then
		sel.pos = sel.pos + tonumber(col) - 1
	end
	vis:feedkeys(scroll)
end

return M
