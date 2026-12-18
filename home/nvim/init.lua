-- Neovim's defaults, a few options, oil for directories, mini.pick for the
-- Space keys and the language servers of each project's flake. The rest is
-- stock (:h lsp-defaults):
--   gO      the file's functions and types      K       hover docs
--   CTRL-]  go to the definition (grd, below)   grr     references
--   grn     rename                              gra     code action
--   ]d [d   next/previous diagnostic            CTRL-W d  its message

vim.g.mapleader = ' '

vim.o.number = true
vim.o.ignorecase = true
-- a tab shows 4 wide, and >> << indent by that (stock: 8)
vim.o.tabstop = 4
vim.o.shiftwidth = 0
-- no ~ on the lines after the end of the file
vim.o.fillchars = 'eob: '

-- no colorscheme: Neovim's default, dark because alacritty's background is
-- (home/alacritty.nix uses the same palette)

-- a thin border around popups (stock: none): floating windows (K, CTRL-S,
-- CTRL-W d, the pickers) and the completion menu
vim.o.winborder = 'single'
vim.o.pumborder = 'single'

-- oil opens directories (nvim ., :e src/) instead of Neovim's own listing, which
-- is read-only; - opens the current file's directory, as in oil's README
vim.g.loaded_nvim_dir_plugin = 1
require('oil').setup()
vim.keymap.set('n', '-', '<cmd>Oil<cr>', { desc = 'open the parent directory' })

-- pairs, in insert mode: ( [ { " ' ` type their closer too, typing the closer
-- steps over it, BS between an empty pair deletes both, Enter between brackets
-- opens a line inside. A ' after a letter (don't) stays single
require('mini.pairs').setup()

-- surroundings, in normal and visual mode: sa adds (saiw) puts ( ) around the
-- word), sd deletes (sd"), sr replaces (sr)]); f t ? are a function call, a
-- tag, one asked for. s alone still substitutes, after 'timeoutlen' (1 s)
require('mini.surround').setup()

-- The language servers come from each project's flake: its devshell (dev,
-- home/shell.nix) puts them on PATH, and the ones found there start, with
-- nvim-lspconfig's settings (its lsp/ files). The name of each, and its program
local servers = {
  gopls = 'gopls',
  golangci_lint_ls = 'golangci-lint-langserver',
  protols = 'protols',
  ts_ls = 'typescript-language-server',
  svelte = 'svelteserver',
  angularls = 'ngserver',
  tailwindcss = 'tailwindcss-language-server',
  html = 'vscode-html-language-server',
  cssls = 'vscode-css-language-server',
  jsonls = 'vscode-json-language-server',
  eslint = 'vscode-eslint-language-server',
  yamlls = 'yaml-language-server',
  marksman = 'marksman',
  taplo = 'taplo',
  dockerls = 'docker-langserver',
  bashls = 'bash-language-server',
  ols = 'ols',
  nixd = 'nixd',
}
for name, program in pairs(servers) do
  if vim.fn.executable(program) == 1 then
    vim.lsp.enable(name)
  end
end
-- a diagnostic's message at the end of its line (stock: a sign and an underline)
vim.diagnostic.config({ virtual_text = true })
-- grd: go to the definition, next to the stock gr keys (grr grn gri grt gra)
vim.keymap.set('n', 'grd', vim.lsp.buf.definition, { desc = 'vim.lsp.buf.definition()' })
-- completion as you type: from the language server, else words of the open
-- buffers (CTRL-N). Inside a call, the function's signature shows in a window.
-- CTRL-N/CTRL-P move, CTRL-Y takes (and expands a snippet, marked S), CTRL-E
-- cancels. The servers are told what it supports (snippets). No info window
-- with the selected item's docs (stock: after 100 ms): the menu already shows
-- the signature, and squeezed beside a wide menu the window was too narrow to
-- read; K on the name shows the docs. mini.completion has no switch for it:
-- the autocommand that opens it (CompleteChanged, its only use) is removed
require('mini.completion').setup()
vim.api.nvim_clear_autocmds({ group = 'MiniCompletion', event = 'CompleteChanged' })
-- the menu shows 12 items at most, the rest scroll (stock: as many as fit)
vim.o.pumheight = 12
vim.lsp.config('*', { capabilities = MiniCompletion.get_lsp_capabilities() })

-- fuzzy pickers: type to filter, CTRL-N/CTRL-P or arrows to move, Enter opens,
-- CTRL-V/CTRL-S in a split, Tab shows a preview, Esc closes. Files and grep use
-- rg: .gitignore'd and hidden files (.env, .github/) are left out. Entries are
-- shown without icons: default_show, whose show_icons is off (stock: the
-- builtin pickers turn it on). The window spans the whole width of Neovim
-- (stock: 61.8%); a function so a resize is followed, mini.pick takes off
-- the border
local mini_pick = require('mini.pick')
mini_pick.setup({
  source = { show = mini_pick.default_show },
  window = { config = function() return { width = vim.o.columns } end },
})
require('mini.extra').setup()
local pick, extra = MiniPick.builtin, MiniExtra.pickers

local function map(keys, action, desc)
  vim.keymap.set('n', '<leader>' .. keys, action, { desc = desc })
end
map('f', pick.files, 'files')
map('b', pick.buffers, 'buffers')
map('g', pick.grep_live, 'grep, as you type')
map('s', function() extra.lsp({ scope = 'workspace_symbol_live' }) end, 'symbols in the project')
map('d', extra.diagnostic, 'diagnostics')
map('h', pick.help, 'help')
map('r', pick.resume, 'reopen the last picker')
map('w', '<cmd>write<cr>', ':write')
map('q', '<cmd>quit<cr>', ':quit')
map('x', '<cmd>exit<cr>', ':exit, write and quit')
map('c', '<cmd>bdelete<cr>', ':bdelete, close the buffer')

-- clues: after a prefix key (Space, g, z, [ ], CTRL-W, ' ` " for marks and
-- registers, CTRL-X and CTRL-R in insert mode), a window lists the keys that
-- can follow, with their desc, after 'delay' (1 s; type on and it never
-- shows). The README's starter set. Set up last: its triggers are
-- buffer-local mappings that must come after the others
local miniclue = require('mini.clue')
miniclue.setup({
  triggers = {
    { mode = { 'n', 'x' }, keys = '<Leader>' },
    { mode = 'n', keys = '[' },
    { mode = 'n', keys = ']' },
    { mode = 'i', keys = '<C-x>' },
    { mode = { 'n', 'x' }, keys = 'g' },
    { mode = { 'n', 'x' }, keys = "'" },
    { mode = { 'n', 'x' }, keys = '`' },
    { mode = { 'n', 'x' }, keys = '"' },
    { mode = { 'i', 'c' }, keys = '<C-r>' },
    { mode = 'n', keys = '<C-w>' },
    { mode = { 'n', 'x' }, keys = 'z' },
  },
  clues = {
    miniclue.gen_clues.square_brackets(),
    miniclue.gen_clues.builtin_completion(),
    miniclue.gen_clues.g(),
    miniclue.gen_clues.marks(),
    miniclue.gen_clues.registers(),
    miniclue.gen_clues.windows(),
    miniclue.gen_clues.z(),
  },
})
