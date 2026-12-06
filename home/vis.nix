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

  # the stock visrc, plus the theme, plus: in st's scrollback (Alt+Space opens it as
  # a *.scrollback file, suckless/default.nix) y in visual mode copies to the
  # clipboard, the + register. Mappings are recursive, so the right side names the
  # yank key action rather than y
  xdg.configFile."vis/visrc.lua".text = ''
    require('vis')

    vis.events.subscribe(vis.events.INIT, function()
      vis:command('set theme mono')
    end)

    vis.events.subscribe(vis.events.WIN_OPEN, function(win)
      if win.file.name and win.file.name:match('%.scrollback$') then
        local yank = '<vis-register>+<vis-operator-yank>'
        win:map(vis.modes.VISUAL, 'y', yank)
        win:map(vis.modes.VISUAL_LINE, 'y', yank)
      end
    end)
  '';
}
