{ ... }:

{
  # notifications: the REC indicator of home/record.nix, the thumbnail of
  # home/screenshot.nix, and any other app that sends one. D-Bus-activated on the
  # first notification (niri-session exports WAYLAND_DISPLAY), nothing to autostart.
  # Stock mako except:
  services.mako = {
    enable = true;
    settings = {
      # the github_light colours of alacritty, niri and wmenu: text #24292f on
      # #ffffff, blue #0366d6 border (stock: white on dark blue)
      background-color = "#ffffff";
      text-color = "#24292f";
      border-color = "#0366d6";
      # close after 5 s when the app sets no timeout (stock: never, until clicked)
      default-timeout = 5000;
      # room for a screenshot thumbnail (stock: 64)
      max-icon-size = 96;

      # the REC indicator, and any app that marks a notification critical: red
      # border, and above fullscreen windows (stock layer: top, under them)
      "urgency=critical" = {
        border-color = "#d73a49";
        layer = "overlay";
      };
    };
  };
}
