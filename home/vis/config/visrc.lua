-- vis's stock visrc.lua (share/vis/visrc.lua) with a few options set

-- load standard vis module, providing parts of the Lua API
require('vis')
require('api')     -- Space f/t, :api
require('project') -- Space e, Space g, :grep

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

-- Space w/q/x: :w, :q, :wq. Not Space wq: when a binding starts a longer one,
-- vis waits for the next key, with no timeout, so Space w would only write on
-- the key after it. vis's own ZZ (:wq) and ZQ (:q!) still work
vis:map(vis.modes.NORMAL, " w", function() vis:command("w") end, "write the file (:w)")
vis:map(vis.modes.NORMAL, " q", function() vis:command("q") end, "close the window (:q)")
vis:map(vis.modes.NORMAL, " x", function() vis:command("wq") end, "write the file and close the window (:wq)")
