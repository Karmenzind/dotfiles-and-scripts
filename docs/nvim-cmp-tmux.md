# Neovim pane completion under RMUX

On 2026-12-02, a blank Neovim buffer in RMUX showed
`server exited unexpectedly` when the third word character was typed.
`home_k/.config/nvim/init.lua` loads `cmp-tmux` when `TMUX` is set and gives
the source the keyword pattern `\w\w\w\+`. The plugin calls
`tmux list-panes -F '#{pane_id}'` through `io.popen`. It reads stdout and
leaves stderr attached to the terminal, so the error can appear over the editor.

The affected instance inherited `TMUX` pointing at
`/private/tmp/rmux-501/default`, while `exepath('tmux')` resolved to
`/opt/homebrew/bin/tmux`. The tmux command returned the exact message and
exit status 1. The `rmux` client listed panes and confirmed the instance's
`TMUX_PANE` on the same server. The unnamed buffer had no attached LSP client,
and Copilot reported it was disabled for the empty filetype.

An isolated Neovim using only `nvim-cmp` and `cmp-tmux` issued no pane query
after `ab`, then issued one query and printed the error after `abc`. The
buffer line was still exactly `abc`. With `TMUX` and `TMUX_PANE` unset, the
same input issued no queries and printed no error.

Verified with Neovim 0.12.5, tmux 3.8, RMUX 0.10.0, `nvim-cmp`
`fe29aba`, and `cmp-tmux` `d4ae7a4`. If the issue recurs after an upgrade,
repeat the pane query with the affected Neovim instance's environment and
compare the two clients before changing completion or LSP settings.

The Neovim configuration now skips `cmp-tmux` when `TMUX` is set and its
value matches `RMUX`. RMUX 0.10.0 exports the same socket, PID, and
session value under both names. A tmux session nested inside RMUX can inherit
`RMUX` while setting its own `TMUX`, so checking for `RMUX` alone would
disable completion inside that tmux session too.

On 2026-12-03, isolated macOS sessions using custom socket paths verified that
typing `abc` in RMUX issued no pane query, while tmux with an inherited
`RMUX` value still offered a word from an adjacent pane. Outside both
multiplexers, `cmp-tmux` remained disabled. Restart Neovim to apply the
startup condition in an existing session.
