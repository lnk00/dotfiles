{ pkgs, ... }:

{
  home.packages = with pkgs; [
    vis
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    # vis's + and * registers (the Wayland clipboard and selection) go through it
    wl-clipboard
  ];
  home.sessionVariables.EDITOR = "vis";

  # GitHub Light syntax colours, to match alacritty's github_light; vis's stock
  # theme uses the 8 terminal colours + bold, unreadable yellow on white
  xdg.configFile."vis/themes/github.lua".source = ./vis-github.lua;

  # vis's stock visrc.lua (share/vis/visrc.lua) with a few options set
  xdg.configFile."vis/visrc.lua".text = ''
    -- load standard vis module, providing parts of the Lua API
    require('vis')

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
