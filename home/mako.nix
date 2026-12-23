{ ... }:

{
  # notifications: the REC indicator of home/record.nix, the thumbnail of niri's
  # screenshots, and any other app that sends one. D-Bus-activated on the
  # first notification (niri-session exports WAYLAND_DISPLAY), nothing to autostart.
  # Stock mako except:
  services.mako = {
    enable = true;
    settings = {
      # the colours of pearl, Tern's theme, as niri and wmenu: text #28242c on
      # #f9f9fc, blue #5e6e8d border (stock: white on dark blue)
      background-color = "#f9f9fc";
      text-color = "#28242c";
      border-color = "#5e6e8d";
      # close after 5 s when the app sets no timeout (stock: never, until clicked)
      default-timeout = 5000;
      # room for a screenshot thumbnail (stock: 64)
      max-icon-size = 96;

      # the REC indicator, and any app that marks a notification critical: red
      # border, and above fullscreen windows (stock layer: top, under them)
      "urgency=critical" = {
        border-color = "#9c5c5c";
        layer = "overlay";
      };
    };
  };
}
