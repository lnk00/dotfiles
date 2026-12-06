{ ... }:

{
  # surf's stock styles[] applies ~/.surf/styles/default.css to every page:
  # pages in grayscale, as close to black and white as the web gets without
  # breaking. Ctrl+Shift+m (surf's Style toggle) shows a page in colour.
  # A filter on the root element keeps position: fixed working
  home.file.".surf/styles/default.css".text = ''
    html { filter: grayscale(100%) !important; }
  '';

  # Tridactyl's keys (f hints, j/k, o/t, yy, d, J/K, ...): surf runs this in its
  # own script world and lets it ask for tabs, clipboard and find
  # (suckless/surf/surf-keyscript.diff). Read once when surf starts
  home.file.".surf/keys.js".source = ./surf-keys.js;

  # links from other programs (claude-code /login, git hosts) open in a new surf window
  xdg.desktopEntries.surf = {
    name = "surf";
    exec = "surf %u";
    terminal = false;
    mimeType = [ "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
  };
  xdg.mimeApps.defaultApplications = {
    "text/html" = "surf.desktop";
    "x-scheme-handler/http" = "surf.desktop";
    "x-scheme-handler/https" = "surf.desktop";
  };
}
