{ config, lib, pkgs, ... }:

let
  palettes = import ./earl-grey.nix pkgs;

  # Helix's earl_grey: a popup like hx's help (ui.help), edged like fuzzel and Jay's
  # split lines (ui.window); critical ones are edged in Helix's error colour
  colors = mode: eg: pkgs.writeText "mako-${mode}.ini" ''
    background-color=${eg.deepspace}
    text-color=${eg.snow}
    border-color=${eg.space}
    progress-color=over ${eg.lacquer}

    [urgency=critical]
    border-color=${eg.blush}
  '';
in
{
  theme.files."mako.ini" = lib.mapAttrs colors palettes;
  theme.reload = ''
    if pgrep -x mako > /dev/null; then ${config.services.mako.package}/bin/makoctl reload || true; fi
  '';

  # D-Bus-activated on the first notification; nothing to autostart
  services.mako = {
    enable = true;
    settings = {
      # the colours of the current mode (theme.nix). mako reads an include in its own
      # scope, so its [urgency=critical] section adds to the one below
      include = "${config.theme.current}/mako.ini";
      # mako's default keeps every notification until it's clicked
      default-timeout = 5000;
      "urgency=critical".default-timeout = 0;
    };
  };
}
