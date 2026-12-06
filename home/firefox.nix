{ lib, pkgs, ... }:

# Firefox in place of surf, which couldn't do Meet without a self-built WebKit.
# Stripped down to the page like surf (userChrome.css), black and white like the
# rest of the desktop, and driven by Tridactyl (on suckless.org/rocks)
let
  blankPort = 7380;
  blankUrl = "http://127.0.0.1:${toString blankPort}/";
  blankPage = pkgs.writeTextDir "index.html" ''
    <!doctype html><meta charset="utf-8"><title>blank</title><body style="background: #fff"></body>
  '';
in
{
  programs.firefox = {
    enable = true;
    # Tridactyl's native messenger: it reads ~/.config/tridactyl/tridactylrc and
    # the theme below from disk
    nativeMessagingHosts = [ pkgs.tridactyl-native ];

    policies = {
      DisableTelemetry = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DisableFeedbackCommands = true;
      DontCheckDefaultBrowser = true;
      NoDefaultBookmarks = true;
      FirefoxHome = {
        Search = false;
        TopSites = false;
        SponsoredTopSites = false;
        Highlights = false;
        Pocket = false;
        SponsoredPocket = false;
        Snippets = false;
        Locked = true;
      };
      FirefoxSuggest = {
        WebSuggestions = false;
        SponsoredSuggestions = false;
        ImproveSuggest = false;
        Locked = true;
      };
      UserMessaging = {
        ExtensionRecommendations = false;
        FeatureRecommendations = false;
        UrlbarInterventions = false;
        SkipOnboarding = true;
        MoreFromMozilla = false;
        Locked = true;
      };
      ExtensionSettings."tridactyl.vim@cmcaine.co.uk" = {
        install_url = "https://addons.mozilla.org/firefox/downloads/latest/tridactyl-vim/latest.xpi";
        installation_mode = "force_installed";
      };
      # ignore the HTML autofocus attribute; Tridactyl's allowautofocus only stops JS .focus()
      Preferences."browser.autofocus" = {
        Value = false;
        Status = "locked";
      };
    };

    profiles.default = {
      id = 0;
      isDefault = true;
      settings = {
        # read userChrome.css and userContent.css below
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        # the blank page below to start; new tabs (and the one that takes the
        # last tab's place) get it through Tridactyl's newtab
        "browser.startup.homepage" = blankUrl;
        "browser.tabs.closeWindowWithLastTab" = false;
        "browser.toolbars.bookmarks.visibility" = "never";
        "browser.aboutConfig.showWarning" = false;
        # light pages, like the rest of the desktop
        "layout.css.prefers-color-scheme.content-override" = 1;
        # Alt alone doesn't pop up the menu bar
        "ui.key.menuAccessKeyFocuses" = false;
      };

      # only the page, like surf: tabs are Tridactyl's (b, J/K, d, u), and the
      # address bar comes back while it's focused (Ctrl+L) or a panel or
      # permission prompt (camera, screen sharing, security key) hangs off it
      userChrome = ''
        #TabsToolbar,
        #PersonalToolbar {
          visibility: collapse !important;
        }
        /* zero height rather than collapsed, so Ctrl+L can still focus it */
        :root:not(:has(#nav-bar:focus-within, panel[panelopen])) #nav-bar {
          min-height: 0 !important;
          max-height: 0 !important;
          overflow: hidden !important;
          opacity: 0;
        }
        #sidebar-header {
          display: none !important;
        }
      '';
    };
  };

  # Firefox keeps extensions off about:blank and its own pages, so a blank page
  # there would have no Tridactyl. This one is served on localhost, where it
  # runs (darkhttpd, from suckless.org/rocks)
  systemd.user.services.blank-page = {
    Unit.Description = "Blank page for Firefox's start and new tabs";
    Service.ExecStart = lib.escapeShellArgs [
      (lib.getExe pkgs.darkhttpd)
      blankPage
      "--addr" "127.0.0.1"
      "--port" (toString blankPort)
      "--no-listing"
      "--no-server-id"
    ];
    Install.WantedBy = [ "default.target" ];
  };

  xdg.configFile."tridactyl/tridactylrc".text = ''
    " this file is the whole truth: Tridactyl keeps settings in its own storage,
    " so back to the defaults first
    sanitise tridactyllocal tridactylsync
    set allowautofocus false
    set newtab ${blankUrl}
    " the mode shows only in ignore mode (Shift+Escape), as with surf
    set modeindicatormodes.normal false
    set modeindicatormodes.insert false
    set modeindicatormodes.input false
    set modeindicatormodes.ex false
    set modeindicatormodes.hint false
    set modeindicatormodes.visual false
    " lowercase hint letters, as with surf
    set hintuppercase false
    colourscheme mono
    " pages in grayscale, as with surf; Ctrl+Shift+m switches the page to colour
    " and back (and so no longer opens Firefox's responsive design mode)
    command monoon js (() => { if (document.getElementById("tridactyl-mono")) return; const s = document.createElement("style"); s.id = "tridactyl-mono"; s.textContent = "html { filter: grayscale(100%) !important; }"; (document.head || document.documentElement).appendChild(s); })()
    command monotoggle js (() => { const s = document.getElementById("tridactyl-mono"); if (s) s.disabled = !s.disabled; })()
    autocmd DocStart .* monoon
    bind <C-M> monotoggle
    " d on the last tab: a blank tab first, then the close, so the window stays.
    " Firefox's own replacement tab would put the keys in the address bar, out of
    " Tridactyl's reach; u still reopens what was closed
    bind d jsb (async () => { const tabs = await browser.tabs.query({ currentWindow: true }); const [cur] = tabs.filter(t => t.active); if (tabs.length === 1) await browser.tabs.create({ url: "${blankUrl}" }); await browser.tabs.remove(cur.id); })()
  '';

  # the command line and hints of surf's keys.js: black on white, monospace,
  # hints inverted with the typed part back to white
  xdg.configFile."tridactyl/themes/mono.css".text = ''
    :root {
      --tridactyl-font-family: monospace;
      --tridactyl-font-family-sans: monospace;
      --tridactyl-font-size: 12pt;
      --tridactyl-bg: #ffffff;
      --tridactyl-fg: #000000;

      --tridactyl-status-bg: #000000;
      --tridactyl-status-fg: #ffffff;
      --tridactyl-status-border: 0;
      --tridactyl-status-border-radius: 0;

      --tridactyl-hintspan-font-family: monospace;
      --tridactyl-hintspan-font-weight: bold;
      --tridactyl-hintspan-fg: #ffffff;
      --tridactyl-hintspan-pressed-fg: #000000;
      --tridactyl-hintspan-bg: #000000;
      --tridactyl-hintspan-border-width: 0;
      --tridactyl-hint-bg: transparent;
      --tridactyl-hint-outline: none;
      --tridactyl-hint-active-bg: transparent;
      --tridactyl-hint-active-outline: 1px solid #000000;

      --tridactyl-cmdl-bg: #ffffff;
      --tridactyl-cmdl-fg: #000000;
      --tridactyl-cmdl-font-family: monospace;
      --tridactyl-cmplt-bg: #ffffff;
      --tridactyl-cmplt-fg: #000000;
      --tridactyl-cmplt-font-family: monospace;
      --tridactyl-cmplt-border-top: 1px solid #000000;
      --tridactyl-header-first-bg: #ffffff;
      --tridactyl-header-second-bg: #ffffff;
      --tridactyl-header-third-bg: #ffffff;
      --tridactyl-header-border-bottom: 1px solid #000000;
      --tridactyl-url-fg: #000000;
      --tridactyl-url-bg: #ffffff;
      --tridactyl-of-fg: #ffffff;
      --tridactyl-of-bg: #000000;
    }
    span.TridactylHintCharPressed {
      background: #ffffff !important;
    }
    #command-line-holder {
      border-top: 1px solid #000000;
    }
    /* Tridactyl's own new tab page, on screen until it moves on to the blank page */
    #trinewtab {
      display: none !important;
    }
  '';

  # links from other programs (claude-code /login, git hosts) open in Firefox
  xdg.mimeApps.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
  };
}
