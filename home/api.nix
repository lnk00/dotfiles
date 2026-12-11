{ pkgs, ... }:

# api (api.sh): API discovery without an LSP. ripgrep lists the procs,
# functions or types of a file, its package, project and standard library with
# a preset regex per language, vis-menu picks one, vis opens it. vis binds it
# to Space f/t (home/vis/config/visrc.lua). odin, go and zig are not inputs:
# they come from each project's devshell (dev, home/shell.nix)
{
  home.packages = [
    (pkgs.writeShellApplication {
      name = "api";
      runtimeInputs = with pkgs; [ ripgrep coreutils gnused gawk git vis ];
      text = builtins.readFile ./api.sh;
    })
  ];
}
