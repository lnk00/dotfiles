-- Space f/t and :api, for the api script (home/api.nix): pick a proc,
-- function or type with fzy, then read it in a new window. :q comes back

local function quote(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

-- the current file: api lists it, its package, its project, then the standard
-- library (core:/base:/vendor: for Odin, std: for Go and Zig). No file (a new
-- buffer): nothing, and api does the same from vis's directory
local function here()
	local file = vis.win and vis.win.file
	if file and file.path then
		return quote(file.path)
	end
	return ""
end

local function api(args)
	-- fullscreen: vis gives the terminal to fzy, which draws on /dev/tty;
	-- stdout and stderr still come back here
	local status, out, err = vis:pipe("api " .. args, true)
	if status ~= 0 or not out then
		-- Escape in fzy exits 1 with no message
		if err and err ~= "" then
			vis:info((err:gsub("\n+$", "")))
		end
		return
	end
	local path, line = out:match("^(.*):(%d+)\n?$")
	if not path or not vis:command("open " .. path) then
		return
	end
	vis.win.selection:to(tonumber(line), 1)
	-- the match at the top of the window, its body below
	vis:feedkeys("zt")
end

vis:map(vis.modes.NORMAL, " f", function() api("-f " .. here()) end, "api: procs and functions: file, package, project, std")
vis:map(vis.modes.NORMAL, " t", function() api("-t " .. here()) end, "api: types: file, package, project, std")

-- :api [-f|-t] [TARGET], e.g. :api core:strings, :api -t net/http, :api std:mem
vis:command_register("api", function(argv)
	local args = {}
	for _, arg in ipairs(argv) do
		table.insert(args, quote(arg))
	end
	if #argv == 0 or argv[#argv]:sub(1, 1) == "-" then
		table.insert(args, here())
	end
	api(table.concat(args, " "))
	return true
end, "api [-f|-t] [TARGET]: pick a proc, function or type with fzy")
