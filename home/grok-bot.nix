{ pkgs, ... }:

let
  # xAI ships Grok Bot for Linux only as .deb/.rpm/AppImage. The url is where the
  # AppImage link on grok.com/bot/download redirects. The in-app updater cannot write
  # to the store, so to update: take the new redirect target from that page, then
  # refresh the hash with `nix store prefetch-file <url>`
  version = "1.6.0";
  src = pkgs.fetchurl {
    url = "https://downloads.cursor.com/grokbot/stable/ac942b3e91e8891c45b496c5a401c5be5ca37abd/linux/x64/Grok_Bot_${version}.AppImage";
    hash = "sha256-FKGHoyJM6MpoCAOvwP66MuMunSFEt11cj13Wkb5zDV4=";
  };
  contents = pkgs.appimageTools.extract { pname = "grok-bot"; inherit version src; };

  grok-bot = pkgs.appimageTools.wrapType2 {
    pname = "grok-bot";
    inherit version src;
    # Electron 43 picks Wayland by itself from XDG_SESSION_TYPE, so no ozone flag
    extraInstallCommands = ''
      install -Dm444 ${contents}/grok-bot.desktop $out/share/applications/grok-bot.desktop
      substituteInPlace $out/share/applications/grok-bot.desktop \
        --replace-fail 'Exec=AppRun' 'Exec=grok-bot'
      cp -r ${contents}/usr/share/icons $out/share/
    '';
  };
in
{
  home.packages = [ grok-bot ];

  # browser sign-in hands back to the app through these schemes
  xdg.mimeApps.defaultApplications = {
    "x-scheme-handler/grokbot" = "grok-bot.desktop";
    "x-scheme-handler/sand" = "grok-bot.desktop";
  };
}
