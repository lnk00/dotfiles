{ pkgs, ... }:

let
  # git's own contrib script: highlights the changed words inside each line
  diffHighlight = "${pkgs.git}/share/git/contrib/diff-highlight/diff-highlight";
in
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
      core.pager = "${diffHighlight} | less";
      interactive.diffFilter = diffHighlight;
      diff.colorMoved = "default";
      diff.algorithm = "histogram";
    };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };
}
