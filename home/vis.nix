{ pkgs, ... }:

{
  home.packages = with pkgs; [
    vis
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the Wayland clipboard and selection) go through it
    wl-clipboard
    # Space e and Space g pickers (home/vis-keys.lua); their rg and git come from default.nix
    # and git.nix
    fzy
  ];
  home.sessionVariables.EDITOR = "vis";

  # GitHub Light syntax colours, to match alacritty's github_light; vis's stock
  # theme uses the 8 terminal colours + bold, unreadable yellow on white
  xdg.configFile."vis/themes/github.lua".source = ./vis-github.lua;

  # ~/.config/vis/lexers comes before vis's own: its zig.lua predates Zig 0.11
  # (old builtin names, no u3/i7 types or \\ strings) and it has no Odin lexer
  xdg.configFile."vis/lexers/zig.lua".source = ./vis-zig.lua;
  xdg.configFile."vis/lexers/odin.lua".source = ./vis-odin.lua;

  # Space f/t and :api: API discovery with the api script (home/api.nix)
  xdg.configFile."vis/api.lua".source = ./vis-api.lua;

  # Space w/q/x (:w, :q, :wq), Space e (a project file with fzy) and Space g /
  # :grep (search the project with rg, pick a match with fzy)
  xdg.configFile."vis/keys.lua".source = ./vis-keys.lua;

  # shell and :e/:open quoting, for api.lua and keys.lua
  xdg.configFile."vis/quote.lua".source = ./vis-quote.lua;

  # vis's stock visrc.lua (share/vis/visrc.lua) with a few options set
  xdg.configFile."vis/visrc.lua".text = ''
    -- load standard vis module, providing parts of the Lua API
    require('vis')
    require('api')
    require('keys')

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
  '';
}
