{ hunk, ... }:

let
  black = "#000000";
  white = "#ffffff";
in
{
  imports = [ hunk.homeManagerModules.default ];

  programs.hunk = {
    enable = true;
    settings = {
      # one column of +/- rows, never side by side
      mode = "unified";

      # black and white, like st: hunk only marks changes with background
      # colours, which st-monochrome would turn all white (or, with the default
      # dark theme, all black). So three states from two colours: removed
      # lines inverted, added lines white, and unchanged lines keep a black
      # line-number column, which the added lines break
      theme = "mono";
      themes.mono = {
        base = "github-light-default";
        label = "Mono";
        background = white;
        panel = white;
        panelAlt = white;
        border = black;
        accent = black;
        accentMuted = black;
        text = black;
        muted = black;
        contextBg = white;
        contextContentBg = white;
        lineNumberBg = black;
        lineNumberFg = white;
        addedBg = white;
        addedContentBg = black;
        removedBg = black;
        removedContentBg = white;
        movedAddedBg = white;
        movedRemovedBg = black;
        addedSignColor = black;
        removedSignColor = white;
        selectedHunk = black;
        badgeAdded = black;
        badgeRemoved = black;
        badgeNeutral = black;
        fileNew = black;
        fileDeleted = black;
        fileRenamed = black;
        fileModified = black;
        fileUntracked = black;
        noteBorder = black;
        noteBackground = white;
        noteTitleBackground = black;
        noteTitleText = white;
      };
    };
  };
}
