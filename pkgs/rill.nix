{
  lib,
  stdenv,
  runCommand,
  fetchFromCodeberg,
  cacert,
  libxkbcommon,
  pkg-config,
  wayland,
  wayland-scanner,
  zig_0_17,
}:
# rill isn't in nixpkgs; this follows nixpkgs' river package (also Zig 0.17)
stdenv.mkDerivation (finalAttrs: {
  pname = "rill";
  version = "0.8.0";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromCodeberg {
    owner = "lzj15";
    repo = "rill";
    tag = finalAttrs.version;
    hash = "sha256-p6NFkIHhgPcPl69hLNcT+VrwL38Rflf7itc76eWnr1E=";
  };

  # zig_0_17.fetchDeps, with two changes. zig reads SSL_CERT_FILE, which stdenv
  # sets to /no-cert-file.crt unless the derivation sets it. And zig 0.17's
  # `zig build --fetch` downloads in parallel and fails at random with
  # TlsInitializationFailed (on the host too), so it is retried: each run only
  # fetches the packages still missing
  zigDeps =
    runCommand "rill-${finalAttrs.version}-zig-deps"
      {
        inherit (finalAttrs) src;
        nativeBuildInputs = [ zig_0_17 ];
        SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
        outputHashMode = "recursive";
        outputHash = "sha256-nip6JZuoq3rgTpzCbluIBcaLKdGVV/us1Rp7eM4qEk4=";
      }
      ''
        export ZIG_GLOBAL_CACHE_DIR=$(mktemp -d)
        runHook unpackPhase
        cd "$sourceRoot"
        for i in $(seq 10); do
          zig build --fetch && break
          [ "$i" = 10 ] && exit 1
        done
        mv "$ZIG_GLOBAL_CACHE_DIR/p" "$out"
      '';

  postConfigure = ''
    ln -s ${finalAttrs.zigDeps} "$ZIG_GLOBAL_CACHE_DIR/p"
  '';

  nativeBuildInputs = [
    pkg-config
    wayland-scanner
    zig_0_17
  ];
  buildInputs = [
    libxkbcommon
    wayland
    # zig-wayland asks pkg-config for wayland-scanner's pkgdatadir, and with
    # strictDeps only buildInputs are on pkg-config's path (as in nixpkgs' river)
    wayland-scanner
  ];

  # libwayland from nixpkgs: rill's own copy is a lazy dependency on a moving
  # GitHub branch archive
  zigBuildFlags = [ "-fsys=wayland" ];

  meta = {
    description = "Minimalist scrolling window manager for river";
    homepage = "https://codeberg.org/lzj15/rill";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    mainProgram = "rill";
  };
})
