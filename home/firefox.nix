{ pkgs, ... }:

# Firefox in place of surf, which couldn't do Meet without a self-built WebKit:
# stock, with the telemetry and suggestions off, driven by Tridactyl (on
# suckless.org/rocks)
{
  programs.firefox = {
    enable = true;
    # Tridactyl's native messenger: it reads ~/.config/tridactyl/tridactylrc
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
        "browser.toolbars.bookmarks.visibility" = "never";
        "browser.aboutConfig.showWarning" = false;
        # light pages, like the rest of the desktop
        "layout.css.prefers-color-scheme.content-override" = 1;
        # Alt alone doesn't pop up the menu bar
        "ui.key.menuAccessKeyFocuses" = false;
      };
    };
  };

  xdg.configFile."tridactyl/tridactylrc".text = ''
    " this file is the whole truth: Tridactyl keeps settings in its own storage,
    " so back to the defaults first
    sanitise tridactyllocal tridactylsync
    set allowautofocus false
  '';

  # links from other programs (claude-code /login, git hosts) open in Firefox
  xdg.mimeApps.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
  };
}
