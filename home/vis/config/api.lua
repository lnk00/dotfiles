-- Space f/t and :api, for the api script (home/api.nix): pick a proc,
-- function or type with fzy, then read it in a new window. :q comes back

local util = require('util')

-- the current file: api lists it, its package, its project, then the standard
-- library (core:/base:/vendor: for Odin, std: for Go and Zig). No file (a new
-- buffer): nothing, and api does the same from vis's directory
local function here()
	local file = vis.win and vis.win.file
	if file and file.path then
		return util.shell(file.path)
	end
	return ""
end

local function api(args)
	local out = util.run("api " .. args)
	if not out then
		return
	end
	local path, line = out:match("^(.*):(%d+)$")
	if path then
		-- the match at the top of the window, its body below
		util.open(path, line, nil, "zt")
	end
end

vis:map(vis.modes.NORMAL, " f", function() api("-f " .. here()) end, "api: procs and functions: file, package, project, std")
vis:map(vis.modes.NORMAL, " t", function() api("-t " .. here()) end, "api: types: file, package, project, std")

-- :api [-f|-t] [TARGET], e.g. :api core:strings, :api -t net/http, :api std:mem
vis:command_register("api", function(argv)
	local args = {}
	for _, arg in ipairs(argv) do
		table.insert(args, util.shell(arg))
	end
	if #argv == 0 or argv[#argv]:sub(1, 1) == "-" then
		table.insert(args, here())
	end
	api(table.concat(args, " "))
	return true
end, "api [-f|-t] [TARGET]: pick a proc, function or type with fzy")
