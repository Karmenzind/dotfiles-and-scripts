# Neovim light mode

`MY_VIM_MODE=light` makes `home_k/.config/nvim/init.lua` skip the heavy parts of
the configuration. It is meant for small machines such as a Raspberry Pi. Any
other value, or no value, gives the full configuration.

Set it outside the repository, per machine. On fish-only machines use
`set -gx MY_VIM_MODE light` in `~/.config/fish/local.fish`; elsewhere, export it
from `~/.config/shrc.ext.local`. Neovim processes that do not inherit the
variable start in full mode.

## What it leaves out

- LSP, Mason, completion, linting and debugging (`load_lsp_plugins`).
- Extra colorschemes and the random theme; it uses the built-in `default`.
- UltiSnips, vim-snippets, Copilot and CodeCompanion.
- nvim-ufo, indent guides, translation, quickui and asyncrun.
- aerial: its outline needs LSP or a parser, and its current version requires
  Neovim 0.12 while Debian 13 packages 0.10.4.
- nvim-treesitter, snacks, alpha, vista, nui, context_filetype and the two help
  file generators. `vim.ui.select` falls back to Neovim's numbered list.

Plugins disabled through lazy.nvim's `cond` are not downloaded on a fresh
install, and are not removed from a machine that already has them.

Light mode always uses Telescope, whose file picker needs `fd`. Debian packages
the binary as `fdfind`, so it also needs an `fd` link.

## Keymaps

A mapping that calls a plugin or module missing in light mode must be guarded by
`is_light`, or it raises a Lua error when pressed. `K` therefore keeps its
built-in behavior in light mode, and `<leader>rn`, `<leader>kd`,
`<leader>V`, `<leader>fc` and `<leader>A` are unmapped.
VS Code mode shares `load_lsp_plugins = false` with light mode but is a separate
case: `vscode_cmd` mappings need `vim.g.vscode`.

## Measurements (2026-12-20)

On a Raspberry Pi 5 (2 GB RAM, SD card, Debian 13, Neovim 0.13.0), a fresh
light install took 15 s and 41 MB for 28 plugins (aerial, since disabled, was
still included). Startup took about 160 ms,
and the editor process used about 24 MB with a Python file open.

Neovim 0.13 reports at startup that `jump.float` in `vim.diagnostic.config` is
deprecated. This is not specific to light mode.
