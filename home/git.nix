{ pkgs, ... }:

{
  programs.git = {
    enable = true;
    signing = {
      key = "6A1D9A8390E3D6F4";
      signByDefault = true;
    };
    settings = {
      user.name = "Damien";
      user.email = "damien@fullenrich.com";
      init.defaultBranch = "main";
      tag.gpgSign = true;
      gpg.program = "gpg";
      # git diff (and add -p, log -p) in st's black and white with its teal
      # accent, cyan: added lines teal, removed ones inverted, as in hunk and
      # gitu; @@ lines, cyan by default, italic so only additions are teal
      color.diff = {
        new = "cyan";
        old = "reverse";
        frag = "italic";
      };
    };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };

  # gitu, a Magit-like git client: s/u stage/unstage at the cursor, c c
  # commit (in vis), P push, F pull, b branch, l l log, r rebase, z stash, h help
  home.packages = [ pkgs.gitu ];

  # Merged over gitu's own defaults. In st every colour but the teal accent
  # (cyan) comes out black, and faint text shows as normal, so the rest stands
  # out with bold, italic, underline or reverse. As in hunk and vis: added
  # lines teal (changed words bold), removed text inverted, keywords and
  # comments teal; gitu's other cyan syntax (builtins, modules) goes back to
  # black. Section and file headers bold
  xdg.configFile."gitu/config.toml".text = ''
    [style]
    section_header = { mods = "BOLD|UNDERLINED" }
    file_header = { mods = "BOLD" }
    hunk_header = { mods = "ITALIC" }

    diff_highlight.tag_old = { mods = "REVERSED" }
    diff_highlight.tag_new = { fg = "cyan", mods = "BOLD" }
    diff_highlight.changed_old = { mods = "REVERSED" }
    diff_highlight.changed_new = { fg = "cyan", mods = "BOLD" }
    diff_highlight.unchanged_old = { mods = "" }
    diff_highlight.unchanged_new = { fg = "cyan", mods = "" }
    syntax_highlight.keyword = { fg = "cyan" }
    syntax_highlight.comment = { fg = "cyan", mods = "" }
    syntax_highlight.function_builtin = { fg = "reset" }
    syntax_highlight.module = { fg = "reset" }

    menu.heading = { mods = "BOLD|UNDERLINED" }
    menu.key = { mods = "BOLD" }
    menu.active_arg = { mods = "REVERSED" }
    picker.matched = { mods = "BOLD|UNDERLINED" }
    error_msg = { mods = "BOLD|REVERSED" }

    # the cursor keeps its thick bar; the rest of a selection gets a thin one,
    # since the dimmed thick bar would look the same
    selection_bar = { symbol = "│" }
  '';
}
