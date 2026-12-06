{ ... }:

{
  # vis's stock theme, but its cursor and selection are painted "white", which st
  # draws as the white background (suckless/st/st-monochrome.diff), so both would
  # vanish. mono inverts them instead
  xdg.configFile."vis/themes/mono.lua".text = ''
    package.loaded['themes/default'] = nil
    require('themes/default')

    local lexers = vis.lexers
    lexers.STYLE_CURSOR = 'reverse'
    lexers.STYLE_CURSOR_PRIMARY = 'reverse'
    lexers.STYLE_SELECTION = 'reverse'
  '';

  # the stock visrc, plus the theme
  xdg.configFile."vis/visrc.lua".text = ''
    require('vis')

    vis.events.subscribe(vis.events.INIT, function()
      vis:command('set theme mono')
    end)
  '';
}
