{ hunk, ... }:

let
  black = "#000000";
  white = "#ffffff";
  # the one colour st lets through (st/config.h, st-monochrome.diff)
  teal = "#008080";
in
{
  imports = [ hunk.homeManagerModules.default ];

  programs.hunk = {
    enable = true;
    settings = {
      # one column of +/- rows, never side by side
      mode = "unified";

      # black and white with st's one accent, teal: st-monochrome turns every
      # other colour black or white (the default dark theme would be all
      # black). Removed lines inverted; added lines with a teal + and line
      # numbers, their changed words white on teal; unchanged lines plain.
      # Keywords and comments teal, as in vis and gitu (the scopes below; an
      # operator is a keyword.operator, kept black)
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
        lineNumberBg = white;
        lineNumberFg = black;
        addedBg = white;
        addedContentBg = teal;
        removedBg = black;
        removedContentBg = white;
        movedAddedBg = white;
        movedRemovedBg = black;
        addedSignColor = teal;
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
        syntax_scopes = {
          "comment" = teal;
          "punctuation.definition.comment" = teal;
          "keyword" = teal;
          "storage.type" = teal;
          "storage.modifier" = teal;
          "keyword.operator" = black;
        };
      };
    };
  };
}
