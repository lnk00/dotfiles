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
      # the first push of a new branch sets origin/<branch> as its upstream:
      # no more push --set-upstream origin <branch>
      push.autoSetupRemote = true;
    };
  };

  # the git commands of ~/.bash_history used 10 times or more (2026-12-11)
  programs.bash.shellAliases = {
    gs = "git status";
    gp = "git push";
    gl = "git pull";
    glm = "git pull origin main"; # main into the current branch
    gco = "git checkout";
    gcm = "git checkout main";
    gcb = "git switch -c"; # a new branch
    gc = "git commit -m";
    # staging, since gitu is gone: hunk by hunk, or all of the current directory
    ga = "git add -p";
    gaa = "git add .";
  };
  # git's completion for those that take a branch or a file. bash-completion loads it on
  # the first `git <Tab>`; __git_complete needs it now
  programs.bash.initExtra = ''
    . ${pkgs.git}/share/bash-completion/completions/git
    __git_complete gp _git_push
    __git_complete gl _git_pull
    __git_complete gco _git_checkout
    __git_complete gcb _git_switch
    __git_complete ga _git_add
  '';

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };
}
