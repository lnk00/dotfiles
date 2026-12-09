{ pkgs, ... }:

{
  home.packages = [ pkgs.qutebrowser ];

  # qutebrowser's defaults, with Google as the start page and search engine and its
  # own interface (not web pages) in the github_light palette of alacritty
  # (home/alacritty.nix), as rill and wmenu
  xdg.configFile."qutebrowser/config.py".text = ''
    # keep settings changed with :set (autoconfig.yml), as without a config.py
    config.load_autoconfig()

    # Google at startup, and for :open without an address (o then Enter)
    # (stock: start.duckduckgo.com for both)
    c.url.start_pages = ["https://www.google.com/"]
    c.url.default_page = "https://www.google.com/"
    # Google for anything typed in :open that isn't an address (stock: DuckDuckGo)
    c.url.searchengines = {"DEFAULT": "https://www.google.com/search?q={}"}

    # no ad/host blocking on local dev servers (a pattern without a port
    # matches every port)
    for host in ["localhost", "127.0.0.1"]:
        config.set("content.blocking.enabled", False, f"*://{host}/*")

    # alacritty's github_light (alacritty-theme)
    bg = "#ffffff"          # background
    fg = "#24292f"          # foreground
    grey = "#6a737d"        # white: dim text
    light = "#d1d5da"       # bright white: panels, borders
    mid = "#959da5"         # bright black
    blue = "#0366d6"        # the accent: rill focused border, wmenu selection
    green = "#22863a"       # bright green (white text reads on it)
    red = "#d73a49"
    red_dark = "#cb2431"
    yellow = "#dbab09"
    yellow_dark = "#b08800"
    purple = "#5a32a3"      # magenta

    # completion (the : command line, open)
    c.colors.completion.fg = [fg, fg, fg]
    c.colors.completion.odd.bg = bg
    c.colors.completion.even.bg = bg
    c.colors.completion.category.fg = fg
    c.colors.completion.category.bg = light
    c.colors.completion.category.border.top = light
    c.colors.completion.category.border.bottom = light
    c.colors.completion.item.selected.fg = bg
    c.colors.completion.item.selected.bg = blue
    c.colors.completion.item.selected.border.top = blue
    c.colors.completion.item.selected.border.bottom = blue
    c.colors.completion.item.selected.match.fg = light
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
    c.colors.hints.match.fg = light
    c.hints.border = "1px solid " + blue

    # key hints
    c.colors.keyhint.fg = fg
    c.colors.keyhint.suffix.fg = blue
    c.colors.keyhint.bg = light

    # messages
    c.colors.messages.error.fg = bg
    c.colors.messages.error.bg = red
    c.colors.messages.error.border = red_dark
    c.colors.messages.warning.fg = fg
    c.colors.messages.warning.bg = yellow
    c.colors.messages.warning.border = yellow_dark
    c.colors.messages.info.fg = fg
    c.colors.messages.info.bg = bg
    c.colors.messages.info.border = light

    # prompts
    c.colors.prompts.fg = fg
    c.colors.prompts.border = "1px solid " + light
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
    c.colors.statusbar.caret.bg = purple
    c.colors.statusbar.caret.selection.fg = bg
    c.colors.statusbar.caret.selection.bg = purple
    c.colors.statusbar.progress.bg = blue
    c.colors.statusbar.url.fg = fg
    c.colors.statusbar.url.error.fg = red
    c.colors.statusbar.url.hover.fg = blue
    c.colors.statusbar.url.success.http.fg = fg
    c.colors.statusbar.url.success.https.fg = green
    c.colors.statusbar.url.warn.fg = yellow_dark

    # tabs: the selected one blue, as the focused window in rill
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
    c.colors.tabs.pinned.odd.bg = light
    c.colors.tabs.pinned.even.fg = fg
    c.colors.tabs.pinned.even.bg = light
    c.colors.tabs.pinned.selected.odd.fg = bg
    c.colors.tabs.pinned.selected.odd.bg = blue
    c.colors.tabs.pinned.selected.even.fg = bg
    c.colors.tabs.pinned.selected.even.bg = blue
  '';
}
