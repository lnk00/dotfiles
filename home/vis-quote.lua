-- quoting for api.lua (Space f/t) and keys.lua (Space e/g)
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

return M
