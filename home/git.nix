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
      diff.colorMoved = "default";
      diff.algorithm = "histogram";
      # the first push of a new branch sets origin/<branch> as its upstream:
      # no more push --set-upstream origin <branch>
      push.autoSetupRemote = true;
    };
    # `claude -w <name>` makes its worktrees in <repo>/.claude/worktrees/: not
    # something to commit, in any repo
    ignores = [ ".claude/worktrees/" ];
  };

  # delta pages git's diffs (diff, log -p, show, blame, add -p): syntax colours,
  # line numbers, and in less n/N jump to the next/previous file
  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      line-numbers = true;
      # syntax colours from the terminal's own 16 (alacritty: Neovim's dark
      # palette), not a theme of delta's (stock: Monokai Extended on dark)
      syntax-theme = "ansi";
    };
  };

  # revdiff: review a diff in a file tree (n/p file, [ ] hunk, Space reviewed,
  # F unreviewed only, q quit): revdiff, revdiff --staged, revdiff main,
  # revdiff HEAD~1 HEAD, --untracked for new files
  home.packages = [ pkgs.revdiff ];
  # stock but for compact mode (Shift+C still toggles it) and the theme:
  # revdiff has no Neovim one, so this is Neovim's dark palette (as alacritty,
  # home/alacritty.nix) in revdiff's theme format, with Neovim's own diff
  # backgrounds (DiffAdd, DiffDelete); the rest of the background is the
  # terminal's. Syntax: chroma has no Neovim style, nord is the nearest
  # (pastel green strings, cyan functions)
  xdg.configFile."revdiff/config".text = ''
    theme = nvim-dark
    compact = true
  '';
  xdg.configFile."revdiff/themes/nvim-dark".text = ''
    # name: nvim-dark
    # description: Neovim's default dark palette, terminal background
    chroma-style = nord
    color-accent = #a6dbff
    color-border = #4f5258
    color-normal = #e0e2ea
    color-muted = #9b9ea4
    color-selected-fg = #14161b
    color-selected-bg = #a6dbff
    color-annotation = #fce094
    color-cursor-fg = #a6dbff
    color-add-fg = #b3f6c0
    color-add-bg = #005523
    color-remove-fg = #ffc0b9
    color-remove-bg = #590008
    color-modify-fg = #fce094
    color-modify-bg = #6b5300
    color-status-fg = #e0e2ea
    color-status-bg = #4f5258
    color-search-fg = #14161b
    color-search-bg = #fce094
  '';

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
    # worktrees (gwt below makes one)
    gwl = "git worktree list";
    gwr = "git worktree remove";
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

    # gwt <branch>: the branch in its own worktree next to the main repo, at
    # ../<repo>.<branch> (a / in the name becomes -), and a shell opens in it: a
    # new tab when run in Tern, else alacritty.
    # The branch keeps the name as typed. An existing branch, local or on origin,
    # is checked out; any other name is a new branch from the current commit.
    # The main repo's untracked env and dev shell files, which git leaves out, are
    # copied over: .env, .env.*, .envrc, flake.nix, flake.lock and the .flake folder
    # (nix develop path:./.flake), at any depth but not inside a folder git doesn't
    # track at all (node_modules), and never over a file the branch already has
    gwt() {
      if [ $# -ne 1 ]; then
        echo 'usage: gwt <branch>' >&2
        return 2
      fi
      local common main dir f
      common=$(git rev-parse --path-format=absolute --git-common-dir) || return
      main=''${common%/.git}
      dir=$main.''${1//\//-}
      if git show-ref --quiet --verify "refs/heads/$1" \
        || git show-ref --quiet --verify "refs/remotes/origin/$1"; then
        git worktree add "$dir" "$1"
      else
        git worktree add -b "$1" "$dir"
      fi || return
      while IFS= read -r -d "" f; do
        f=''${f%/} # a folder comes with a trailing /
        [ -e "$dir/$f" ] && continue
        case ''${f##*/} in
          .env | .env.* | .envrc | flake.nix | flake.lock | .flake)
            mkdir -p "$dir/$(dirname "$f")" && cp -a "$main/$f" "$dir/$f" \
              && echo "copied $f" ;;
        esac
      done < <(
        # ignored ones (an ignored folder like node_modules is one entry, not read),
        # then untracked ones that aren't ignored, file by file
        git -C "$main" ls-files -z --others --ignored --exclude-standard --directory
        git -C "$main" ls-files -z --others --exclude-standard
      )
      if [ -n "$TERN_PANE" ]; then
        tern new tab --cwd "$dir"
      else
        setsid -f alacritty --working-directory "$dir" > /dev/null 2>&1
      fi
    }
    __git_complete gwt _git_switch
  '';

  programs.gh = {
    enable = true;
    settings.git_protocol = "ssh";
  };
}
