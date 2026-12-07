{ pkgs, ... }:

let
  # LSP client for vis; main is the branch for vis 0.9's communicate API.
  # vis-lspc.diff (ours) fixes diagnostics highlighting with this vis build,
  # go-to-definition with ols, and the language ids typescript-language-server
  # gets
  vis-lspc = pkgs.applyPatches {
    name = "vis-lspc";
    src = pkgs.fetchFromGitLab {
      owner = "muhq";
      repo = "vis-lspc";
      rev = "9d0f7a0b82b1983b44636259733d6d2c39497315";
      hash = "sha256-lA9ZzYeq7td5x5mBE8hCc7xzbRNMl8slm0H4o1P9dlc=";
    };
    patches = [ ./vis/vis-lspc.diff ];
  };
in
{
  # vis's stock theme, made for black and white with one accent. st draws every
  # colour as black or white except cyan, which is the teal accent
  # (suckless/st/st-monochrome.diff):
  # - keywords and comments are teal; the other token styles are plain, since
  #   st draws bold black as teal too and the stock theme makes most of them
  #   bold (constants and operators were also its cyan)
  # - in diffs (git commit -v) added lines are teal and removed ones inverted,
  #   as in hunk, gitu and git diff
  # - the stock cursor and selection are painted "white", which st draws as the
  #   white background, so both would vanish: mono inverts them instead
  # - embedded code (Markdown code blocks, as in the LSP hover docs) is bold,
  #   so teal, rather than the stock blue background, an inverted block here
  xdg.configFile."vis/themes/mono.lua".text = ''
    package.loaded['themes/default'] = nil
    require('themes/default')

    local lexers = vis.lexers
    lexers.STYLE_KEYWORD = 'fore:cyan,bold'
    lexers.STYLE_COMMENT = 'fore:cyan'
    for _, name in ipairs({ 'ATTRIBUTE', 'CLASS', 'CONSTANT', 'DEFINITION',
        'FUNCTION', 'LABEL', 'NUMBER', 'OPERATOR', 'REGEX', 'STRING',
        'PREPROCESSOR', 'TAG', 'TYPE', 'VARIABLE' }) do
      lexers['STYLE_' .. name] = ""
    end
    lexers.STYLE_ADDITION = 'fore:cyan'
    lexers.STYLE_DELETION = 'reverse'
    lexers.STYLE_CURSOR = 'reverse'
    lexers.STYLE_CURSOR_PRIMARY = 'reverse'
    lexers.STYLE_SELECTION = 'reverse'
    lexers.STYLE_EMBEDDED = 'bold'
    lexers.STYLE_CODE = 'bold'
  '';

  # vis has no Odin or Svelte lexer (both ours); ~/.config/vis/lexers comes
  # before its own
  xdg.configFile."vis/lexers/odin.lua".source = ./vis/odin.lua;
  xdg.configFile."vis/lexers/svelte.lua".source = ./vis/svelte.lua;
  xdg.configFile."vis/plugins/vis-lspc".source = vis-lspc;
  xdg.configFile."vis/plugins/fzy-open.lua".source = ./vis/fzy-open.lua;
  xdg.configFile."vis/plugins/recent.lua".source = ./vis/recent.lua;

  # the stock visrc, plus the theme, plus:
  # - .odin files are Odin and .svelte files Svelte (the lexers above); .mts
  #   and .cts files are TypeScript. vis has Go, JavaScript and TypeScript
  # - vis-lspc, with ols for Odin and svelteserver (svelte-language-server)
  #   for Svelte; vis-lspc itself has gopls for Go and
  #   typescript-language-server for JavaScript and TypeScript, which runs the
  #   project's node_modules/typescript. Language servers come from each
  #   project's flake (start vis in its `dev` shell), so only the ones on PATH
  #   when vis starts are kept: vis-lspc warns about a configured server it
  #   can't find.
  #   gd / Ctrl+] definition (Ctrl+t back), gr references, K hover,
  #   Ctrl+Space completion, Space e/n/N diagnostics, :lspc-rename,
  #   :lspc-format. A line with an error has its number inverted, one with a
  #   warning or hint underlined. Servers' own messages show from warnings up
  #   (message_level 2), so gopls's "Finished loading packages" doesn't. Docs
  #   (K) open in their own window below the file (show_message 'open' and
  #   suckless/vis/vis-split-below.diff) with the cursor in it; q closes it
  # - fzy-open (ours, vis/fzy-open.lua): Space f or :fzy picks a file under
  #   the working directory with fzy and opens it in the current window
  # - recent (ours, vis/recent.lua): Space b or :recent picks one of the files
  #   opened lately under the working directory, newest first, as helix's
  #   buffer picker; vis keeps the list in ~/.local/state/vis/recent
  # - every window: relative line numbers (the cursor's line shows its own
  #   number), at least 3 columns for them (numberwidth counts the space
  #   after the number too, hence 4) so the text doesn't shift as a file
  #   grows past 9 or 99 lines, and no ~ on the lines after the end of the file
  # - in st's scrollback (Alt+Space opens it as a *.scrollback file,
  #   suckless/default.nix) y in visual mode copies to the clipboard, the +
  #   register. Mappings are recursive, so the right side names the yank key
  #   action rather than y
  xdg.configFile."vis/visrc.lua".text = ''
    require('vis')

    vis.ftdetect.extensions.odin = 'odin'
    vis.ftdetect.extensions.svelte = 'svelte'
    vis.ftdetect.extensions.mts = 'typescript'
    vis.ftdetect.extensions.cts = 'typescript'

    local lspc = require('plugins/vis-lspc')
    lspc.ls_map.odin = { name = 'ols', cmd = 'ols', roots = { 'ols.json', '.git' } }
    lspc.ls_map.svelte = {
      name = 'svelte',
      cmd = 'svelteserver --stdio',
      roots = { 'svelte.config.js', 'package.json' },
    }
    local function on_path(exe)
      for dir in (os.getenv('PATH') or ""):gmatch('[^:]+') do
        local f = io.open(dir .. '/' .. exe)
        if f then
          f:close()
          return true
        end
      end
      return false
    end
    for syntax, ls in pairs(lspc.ls_map) do
      if not on_path(ls.cmd:match('%S+')) then
        lspc.ls_map[syntax] = nil
      end
    end
    lspc.message_level = 2
    lspc.diagnostic_styles = {
      error = 'reverse',
      warning = 'underlined',
      information = 'underlined',
      hint = 'underlined',
    }
    lspc.show_message = 'open'

    require('plugins/fzy-open')
    require('plugins/recent')

    vis.events.subscribe(vis.events.INIT, function()
      vis:command('set theme mono')
    end)

    vis.events.subscribe(vis.events.WIN_OPEN, function(win)
      vis:command('set relativenumbers on')
      vis:command('set numberwidth 4')
      vis:command('set showeof off')
      if win.file.name and win.file.name:match('%.scrollback$') then
        local yank = '<vis-register>+<vis-operator-yank>'
        win:map(vis.modes.VISUAL, 'y', yank)
        win:map(vis.modes.VISUAL_LINE, 'y', yank)
      end
    end)
  '';
}
