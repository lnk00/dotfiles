{ pkgs, ... }:

let
  # the background of the interface (NvimDarkGrey2), as alacritty
  bg = "#14161b";

  # the blank page: an empty page in bg. Not about:blank with
  # colors.webpage.bg: dark mode (on in autoconfig.yml) paints any page that
  # sets no background #121212 whatever that says; one that sets its own keeps it
  blank = pkgs.writeText "blank.html" ''
    <!DOCTYPE html>
    <title>blank</title>
    <style>html { background: ${bg} }</style>
  '';
in
{
  home.packages = [ pkgs.qutebrowser ];

  # qutebrowser's defaults, with a blank start page, Google as the search engine and its
  # own interface in the Neovim dark palette of alacritty
  # (home/alacritty.nix), as niri and wmenu, and dark web pages where a site has them
  xdg.configFile."qutebrowser/config.py".text = ''
    # keep settings changed with :set (autoconfig.yml), as without a config.py
    config.load_autoconfig()

    # a blank page at startup, and for :open without an address (o then Enter)
    # (stock: start.duckduckgo.com for both)
    c.url.start_pages = ["file://${blank}"]
    c.url.default_page = "file://${blank}"
    # Google for anything typed in :open that isn't an address (stock: DuckDuckGo)
    c.url.searchengines = {"DEFAULT": "https://www.google.com/search?q={}"}

    # no tab bar: tabs are still there (J/K, gt to pick one, [n/m] in the
    # status bar) (stock: always)
    c.tabs.show = "never"

    # no ad/host blocking on local dev servers (a pattern without a port
    # matches every port)
    for host in ["localhost", "127.0.0.1"]:
        config.set("content.blocking.enabled", False, f"*://{host}/*")

    # sites that have a dark version show it (prefers-color-scheme: dark);
    # the others stay as they are (stock: auto, which here meant light)
    c.colors.webpage.preferred_color_scheme = "dark"

    # Neovim's default dark palette, as alacritty (alacritty-theme nvim_dark)
    bg = "${bg}"          # NvimDarkGrey2: background (the let above)
    fg = "#e0e2ea"          # NvimLightGrey2: text
    grey = "#9b9ea4"        # NvimLightGrey4: dim text
    panel = "#2c2e33"       # NvimDarkGrey3: panels, borders
    mid = "#4f5258"         # NvimDarkGrey4
    blue = "#a6dbff"        # NvimLightBlue: the accent, as the wmenu selection
    blue_dark = "#004c73"   # NvimDarkBlue: matched letters on the accent
    green = "#b3f6c0"       # NvimLightGreen
    red = "#ffc0b9"         # NvimLightRed
    yellow = "#fce094"      # NvimLightYellow
    magenta = "#ffcaff"     # NvimLightMagenta
    # blue, green, red, yellow and magenta are light: text on them is in bg

    # completion (the : command line, open)
    c.colors.completion.fg = [fg, fg, fg]
    c.colors.completion.odd.bg = bg
    c.colors.completion.even.bg = bg
    c.colors.completion.category.fg = fg
    c.colors.completion.category.bg = panel
    c.colors.completion.category.border.top = panel
    c.colors.completion.category.border.bottom = panel
    c.colors.completion.item.selected.fg = bg
    c.colors.completion.item.selected.bg = blue
    c.colors.completion.item.selected.border.top = blue
    c.colors.completion.item.selected.border.bottom = blue
    c.colors.completion.item.selected.match.fg = blue_dark
    c.colors.completion.match.fg = blue
    c.colors.completion.scrollbar.fg = mid
    c.colors.completion.scrollbar.bg = bg

    # downloads
    c.colors.downloads.bar.bg = bg
    c.colors.downloads.start.fg = bg
    c.colors.downloads.start.bg = blue
    c.colors.downloads.stop.fg = bg
    c.colors.downloads.stop.bg = green
    c.colors.downloads.error.fg = bg
    c.colors.downloads.error.bg = red

    # hints (f)
    c.colors.hints.fg = bg
    c.colors.hints.bg = blue
    c.colors.hints.match.fg = blue_dark
    c.hints.border = "1px solid " + blue

    # key hints
    c.colors.keyhint.fg = fg
    c.colors.keyhint.suffix.fg = blue
    c.colors.keyhint.bg = panel

    # messages
    c.colors.messages.error.fg = bg
    c.colors.messages.error.bg = red
    c.colors.messages.error.border = red
    c.colors.messages.warning.fg = bg
    c.colors.messages.warning.bg = yellow
    c.colors.messages.warning.border = yellow
    c.colors.messages.info.fg = fg
    c.colors.messages.info.bg = bg
    c.colors.messages.info.border = panel

    # prompts
    c.colors.prompts.fg = fg
    c.colors.prompts.border = "1px solid " + panel
    c.colors.prompts.bg = bg
    c.colors.prompts.selected.fg = bg
    c.colors.prompts.selected.bg = blue

    # status bar, per mode
    c.colors.statusbar.normal.fg = fg
    c.colors.statusbar.normal.bg = bg
    c.colors.statusbar.insert.fg = bg
    c.colors.statusbar.insert.bg = green
    c.colors.statusbar.passthrough.fg = bg
    c.colors.statusbar.passthrough.bg = blue
    c.colors.statusbar.private.fg = bg
    c.colors.statusbar.private.bg = grey
    c.colors.statusbar.command.fg = fg
    c.colors.statusbar.command.bg = bg
    c.colors.statusbar.command.private.fg = bg
    c.colors.statusbar.command.private.bg = grey
    c.colors.statusbar.caret.fg = bg
    c.colors.statusbar.caret.bg = magenta
    c.colors.statusbar.caret.selection.fg = bg
    c.colors.statusbar.caret.selection.bg = magenta
    c.colors.statusbar.progress.bg = blue
    c.colors.statusbar.url.fg = fg
    c.colors.statusbar.url.error.fg = red
    c.colors.statusbar.url.hover.fg = blue
    c.colors.statusbar.url.success.http.fg = fg
    c.colors.statusbar.url.success.https.fg = green
    c.colors.statusbar.url.warn.fg = yellow

    # tabs: the selected one light blue, as the wmenu selection
    c.colors.tabs.bar.bg = bg
    c.colors.tabs.indicator.start = blue
    c.colors.tabs.indicator.stop = green
    c.colors.tabs.indicator.error = red
    c.colors.tabs.odd.fg = grey
    c.colors.tabs.odd.bg = bg
    c.colors.tabs.even.fg = grey
    c.colors.tabs.even.bg = bg
    c.colors.tabs.selected.odd.fg = bg
    c.colors.tabs.selected.odd.bg = blue
    c.colors.tabs.selected.even.fg = bg
    c.colors.tabs.selected.even.bg = blue
    c.colors.tabs.pinned.odd.fg = fg
    c.colors.tabs.pinned.odd.bg = panel
    c.colors.tabs.pinned.even.fg = fg
    c.colors.tabs.pinned.even.bg = panel
    c.colors.tabs.pinned.selected.odd.fg = bg
    c.colors.tabs.pinned.selected.odd.bg = blue
    c.colors.tabs.pinned.selected.even.fg = bg
    c.colors.tabs.pinned.selected.even.bg = blue
  '';
}
