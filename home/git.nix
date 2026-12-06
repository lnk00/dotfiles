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
    };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };

  # gitu, a Magit-like git client: s/u stage/unstage at the cursor, c c
  # commit (in vis), P push, F pull, b branch, l l log, r rebase, z stash, h help
  home.packages = [ pkgs.gitu ];

  # Merged over gitu's own defaults. Its colours all come out black in st
  # (st-monochrome), and faint text shows as normal, so what has to stand out
  # does it with bold, italic, underline or reverse: removed text inverted and
  # added text bold (as in hunk), section and file headers bold
  xdg.configFile."gitu/config.toml".text = ''
    [style]
    section_header = { mods = "BOLD|UNDERLINED" }
    file_header = { mods = "BOLD" }
    hunk_header = { mods = "ITALIC" }

    diff_highlight.tag_old = { mods = "REVERSED" }
    diff_highlight.tag_new = { mods = "BOLD" }
    diff_highlight.changed_old = { mods = "REVERSED" }
    diff_highlight.changed_new = { mods = "BOLD" }
    diff_highlight.unchanged_old = { mods = "" }
    diff_highlight.unchanged_new = { mods = "" }
    syntax_highlight.comment = { mods = "ITALIC" }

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
