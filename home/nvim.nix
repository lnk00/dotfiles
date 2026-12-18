{ pkgs, ... }:

# Neovim, stock but for init.lua (nvim/init.lua). Plugins from nixpkgs, loaded
# at start: oil.nvim (a directory as a buffer you edit to rename, move,
# delete), mini.pick + mini.extra (fuzzy pickers on the Space keys),
# mini.pairs (closes brackets and quotes as you type), mini.surround (add,
# delete, replace the brackets or quotes around text: sa sd sr),
# mini.completion (completion as you type, docs and signature windows),
# mini.clue (after Space, g, z, [ ], CTRL-W, " and the other prefix keys, a
# window lists the keys that can follow) and nvim-lspconfig (only its lsp/ folder: how to start each server, for
# vim.lsp.enable). No theme plugin: Neovim's own default, dark.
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
      mini-pairs
      mini-surround
      mini-completion
      mini-clue
      nvim-lspconfig
    ];
    initLua = builtins.readFile ./nvim/init.lua;
  };
}
