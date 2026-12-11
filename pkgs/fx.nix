{
  lib,
  stdenv,
  fetchFromGitHub,
  makeWrapper,
  zig_0_17,
}:
# fx (vercel-labs) isn't in nixpkgs. Built from source like pkgs/rill.nix, minus
# rill's zigDeps step: fx has no Zig dependencies
stdenv.mkDerivation (finalAttrs: {
  pname = "fx";
  version = "0.0.20";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "vercel-labs";
    repo = "fx";
    tag = "v${finalAttrs.version}";
    hash = "sha256-zZLMPM8X0vvn7I+EpsQ0wkH0IvB0QYGuAXsxk1qyAWs=";
  };

  nativeBuildInputs = [
    makeWrapper
    zig_0_17
  ];

  # fx updates itself in the background, and a store path can't change
  # (nixpkgs wraps claude-code with DISABLE_AUTOUPDATER=1 for the same reason)
  postInstall = ''
    wrapProgram $out/bin/fx --set FX_AUTO_UPGRADE 0
  '';

  meta = {
    description = "Tiny, open, embeddable, native coding agent";
    homepage = "https://fx.sh";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    mainProgram = "fx";
  };
})
