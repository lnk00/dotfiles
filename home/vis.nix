{ ... }:

{
  # vis has no Odin or Svelte lexer (both ours); ~/.config/vis/lexers comes
  # before its own
  xdg.configFile."vis/lexers/odin.lua".source = ./vis/odin.lua;
  xdg.configFile."vis/lexers/svelte.lua".source = ./vis/svelte.lua;

  # the stock visrc and theme, plus:
  # - .odin files are Odin and .svelte files Svelte (the lexers above); .mts
  #   and .cts files are TypeScript
  # - every window: relative line numbers, at least 3 columns for them
  #   (numberwidth counts the space after the number too, hence 4), and no ~
  #   on the lines after the end of the file
  xdg.configFile."vis/visrc.lua".text = ''
    require('vis')

    vis.ftdetect.extensions.odin = 'odin'
    vis.ftdetect.extensions.svelte = 'svelte'
    vis.ftdetect.extensions.mts = 'typescript'
    vis.ftdetect.extensions.cts = 'typescript'

    vis.events.subscribe(vis.events.WIN_OPEN, function(win)
      vis:command('set relativenumbers on')
      vis:command('set numberwidth 4')
      vis:command('set showeof off')
    end)
  '';
}
