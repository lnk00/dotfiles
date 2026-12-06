{ pkgs, ... }:

# The suckless desktop: dwm, st, dmenu, slstatus, slock, tabbed and surf on X11,
# started with startx from tty1 (home/xinit.nix). Every tool builds from its stock
# config.def.h unless a config.h sits next to this file; each config.h lists its
# deltas at the top. Everything is black on white; slstatus is fully stock
{
  nixpkgs.overlays = [
    (final: prev: {
      dwm = prev.dwm.override {
        conf = ./dwm/config.h;
        # in this order: barborder was made on top of the other two
        patches = [
          ./dwm/dwm-colorbar-rebased.diff
          ./dwm/dwm-fullgaps-6.4.diff
          ./dwm/dwm-barborder.diff
        ];
      };
      dmenu = prev.dmenu.override { conf = ./dmenu/config.h; };
      tabbed = prev.tabbed.override { customConfig = builtins.readFile ./tabbed/config.h; };
      slock = prev.slock.override { conf = builtins.readFile ./slock/config.h; };

      # scrollback binds Shift+PageUp/PageDown and Shift+wheel; monochrome (ours)
      # draws every colour as black or white, so programs' own colours can't
      # break the black on white; externalpipe + history (ours) hand the whole
      # scrollback to st-scrollback on Alt+Space. In this order: each later
      # patch was made on top of the ones before
      st = prev.st.override {
        conf = builtins.readFile ./st/config.h;
        patches = [
          ./st/st-scrollback-0.9.2.diff
          ./st/st-scrollback-mouse-0.9.2.diff
          ./st/st-monochrome.diff
          ./st/st-externalpipe-rebased.diff
          ./st/st-externalpipe-history.diff
        ];
      };

      # st's Alt+Space pipes the scrollback and the screen in; this opens it in vis,
      # in a new st window, at the last line. vis keeps only its last +command, so
      # the .scrollback suffix is what tells home/vis.nix to make y copy to the
      # clipboard in that window
      st-scrollback = final.writeShellApplication {
        name = "st-scrollback";
        runtimeInputs = [ final.coreutils final.st final.vis ];
        text = ''
          f=$(mktemp --suffix=.scrollback)
          trap 'rm -f "$f"' EXIT
          cat > "$f"
          st -e vis '+$' "$f"
        '';
      };

      # nixpkgs' surf takes patches but no config, so config.h is copied in after
      # them; the Makefile only makes config.h when it's missing
      surf = (prev.surf.override {
        patches = [
          ./surf/surf-searchengines-rebased.diff
          ./surf/surf-clipboard-20200112-a6a8878.diff
          # ours: runs ~/.surf/keys.js (home/surf.nix) with a channel to surf
          ./surf/surf-keyscript.diff
          # ours: security keys through libfido2, for sites like Google
          ./surf/surf-webauthn.diff
          # ours: a crash page instead of a crash
          ./surf/surf-crash.diff
        ];
      }).overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ final.libfido2 ];
        # Mesa's zink (OpenGL on Vulkan, nouveau's default on this card) crashes
        # WebKit's web process on YouTube: surf gets Mesa's CPU renderer (llvmpipe)
        # instead. Turning WebKit's acceleration off doesn't work: it aborts on
        # YouTube's view transitions
        preFixup = (old.preFixup or "") + ''
          gappsWrapperArgs+=(--set LIBGL_ALWAYS_SOFTWARE 1)
        '';
        # webauthn.h: the two WebAuthn scripts as C strings for surf-webauthn.diff
        postPatch = (old.postPatch or "") + ''
          cp ${./surf/config.h} config.h
          {
            for part in page bridge; do
              printf 'static const char webauthn%s[] =\n' "$part"
              sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/^/"/' -e 's/$/\\n"/' \
                ${./surf}/webauthn-$part.js
              printf ';\n'
            done
          } > webauthn.h
        '';
      });
    })
  ];

  services.xserver = {
    enable = true;
    videoDrivers = [ "modesetting" ];
    # card1, the AMD iGPU (10:00.0), is the boot VGA device, but the monitor hangs
    # off the 4060 Ti (01:00.0)
    deviceSection = ''
      BusID "PCI:1:0:0"
    '';
    # no display manager: getty, then startx (home/xinit.nix)
    displayManager.startx.enable = true;
  };

  # the Magic Trackpad scrolls half as fast as libinput's default (15); tapping is
  # already off by default
  services.libinput.touchpad.additionalOptions = ''
    Option "ScrollPixelDistance" "30"
  '';

  # setuid wrapper; run slock from dmenu
  programs.slock.enable = true;

  environment.systemPackages = with pkgs; [
    dwm
    st
    st-scrollback
    dmenu
    slstatus
    tabbed
    surf
    vis
    # vis's filetype plugin runs `file --mime-type` on files it can't place by name;
    # without it the shell's error lands on top of vis's screen
    file
    xclip
  ];
  environment.variables.EDITOR = "vis";
}
