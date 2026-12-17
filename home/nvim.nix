{ pkgs, ... }:

# Neovim, stock but for init.lua (nvim/init.lua). Plugins from nixpkgs, loaded
# at start: oil.nvim (a directory as a buffer you edit to rename, move,
# delete), mini.pick + mini.extra (fuzzy pickers on the Space keys),
# nvim-lspconfig (only its lsp/ folder: how to start each server, for
# vim.lsp.enable) and github-nvim-theme (alacritty's github_light).
#
# No language server here: each project's flake has its own in its devshell
# (dev, home/shell.nix), and init.lua starts the ones it finds on PATH. For
# /etc/nixos that is nixd, from flake.nix
{
  programs.neovim = {
    enable = true;
    # EDITOR=nvim
    defaultEditor = true;
    plugins = with pkgs.vimPlugins; [
      oil-nvim
      mini-pick
      mini-extra
      nvim-lspconfig
      github-nvim-theme
    ];
    initLua = builtins.readFile ./nvim/init.lua;
  };
}
