# RMUX on Windows: compatibility notes

The repository's standalone RMUX configuration is shared by Linux, macOS, and
Windows; see [rmux.md](./rmux.md) for its architecture and common verification.
This document records only native Windows compatibility findings and guarded
workarounds.

Most findings were verified against RMUX 0.10.0 on native Windows ConPTY; the
RMUX 0.11.0 section below lists what was re-verified and what was not. They are
version-scoped; use a fresh isolated server after every upgrade.

## Configuration architecture

- Keep `home_k/.rmux.conf` standalone. RMUX 0.10 parses much more tmux syntax,
  but `home_k/.tmux.conf` still contains Unix-only TPM plugins, shell jobs,
  clipboard commands, and terminal assumptions.
- The live `~/.rmux.conf` should remain a symlink into this repository.
- Set `default-shell` to `pwsh.exe` only inside the native Windows
  `USERPROFILE` runtime guard. Without the explicit setting, RMUX can create a
  split pane with `cmd.exe` even when the original pane is pwsh. The PowerShell
  profile also makes the real `$PSHOME\pwsh.exe` discoverable to RMUX 0.10.0
  when PowerShell was installed as an MSIX package. Existing servers must be
  restarted so the daemon inherits that PATH; reloading the configuration is
  insufficient.
- Keep the explicit `-c "#{pane_current_path}"` on pane/window creation.
  PowerShell emits OSC 7 on prompt redraw so RMUX can track a ConPTY pane's
  current directory; a control test using `cmd.exe` without OSC 7 remained at
  the pane's initial directory.
- Use `status-justify absolute-centre` for the window list. Plain `centre`
  centers within the space left after `status-left` and `status-right`; because
  those sections have different widths, it does not place the list at the
  terminal's geometric center.
- Keep status decoration in portable Unicode rather than Powerline private-use
  glyphs. RMUX 0.9.1 parses bold and italic inline styles and accounts for emoji
  width. The active window keeps the existing white-on-red palette and uses a
  dark `▐` half-block as a terminal-safe shadow approximation; terminals cannot
  render a real blurred or offset shadow.

## RMUX 0.11.0 verification (2026-12-05)

RMUX 0.11.0 moves detached RPC to wire version 9; it is not compatible with
0.10 daemons (wire version 8). `rmux capabilities --human` reported version
0.11.0 and wire version 9, and every running daemon process was the 0.11.0
build.

Changes made for 0.11.0:

- The client still auto-detects only `sync`, `bpaste`, `mouse`, `clipboard`,
  and `title` on Windows, without `cstyle`. Since upstream #211, a
  wildcard-only `terminal-features` entry also matches the empty outer `TERM`
  (see `apply_terminal_feature_options` in
  `crates/rmux-server/src/outer_terminal/features.rs`). `.rmux.conf` now
  sets `terminal-features[50]` to `*:cstyle` behind the `USERPROFILE` guard,
  and the profile wrapper no longer adds `-T cstyle`.
- The fixed index keeps reloads idempotent. The 0.11.0 default value is not
  empty: indices 0-2 hold `xterm*:clipboard:ccolour:cstyle:focus:title`,
  `screen*:title`, and `rxvt*:ignorefkeys`. `set -g terminal-features ...`
  without an index replaces all three, and `-as` appends a duplicate on every
  `source-file`. Index 50 leaves room for future defaults; re-check
  `show-options -g terminal-features` on an empty config after upgrades.
- The `$PSHOME` PATH workaround now also covers 0.11.0, which still rejects
  `%LOCALAPPDATA%\Microsoft\WindowsApps` aliases (`crates/rmux-os/src/shell.rs`).

Verified on this host with fresh isolated servers:

- With the repository config, Windows Terminal clients attached with an empty
  `TERM` and without `-T` report `client_termfeatures` containing `cstyle`.
  Without the `*:cstyle` entry, an empty-`TERM` client lacked `cstyle`.
- The initial pane, `split-window`, and `new-window` all report `pwsh.exe`.
  This host's PowerShell is not MSIX (`$PSHOME` is under Program Files and
  already on PATH), so the wrapper's PATH change is a no-op here and the
  with/without-PATH comparison for MSIX is **not verified** on 0.11.0.
- The root-table `C-d` binding is still loaded.
- After three `source-file` reloads, `show-options -g terminal-features` still
  shows the three defaults plus a single `[50] *:cstyle`. A client attached
  after the reloads still reports `cstyle`; a control server whose config
  lacks this line gives an empty-`TERM` client no `cstyle`.

**Not verified** on 0.11.0 (need a person at the keyboard): the visible cursor
shapes in PSReadLine Vi modes and Neovim, physical Ctrl+D, and physical
Ctrl+Shift+V bracketed paste.

## RMUX 0.10.0 verification

RMUX 0.10.0 moves detached RPC from wire version 5 to 8 and is not compatible
with 0.9.x daemons. Stop old servers during the upgrade and validate against a
fresh socket. The installed client, attached client, and daemon were all
verified as 0.10.0. See the
[upstream 0.10.0 release notes](https://github.com/Helvesec/rmux/releases/tag/v0.10.0).

The release fixes additional fragmented Windows bracketed-paste cases and adds
the `title` client feature, but it still does not auto-detect `cstyle`. Keep the
version-scoped cursor workaround described below. `set-titles` remains off to
match the shared tmux configuration; the new capability is not a reason to
change terminal-tab titles implicitly.

### PowerShell MSIX shell resolution

PowerShell 7.6.9 installed through MSIX exposes `pwsh.exe` on the normal user
PATH through `%LOCALAPPDATA%\Microsoft\WindowsApps`. RMUX 0.10.0 (and 0.11.0) deliberately
rejects executables in that per-user alias directory as ConPTY shell
candidates. It accepts the real packaged executable below
`%ProgramFiles%\WindowsApps`, but that directory is versioned and is not on
PATH by default.

Consequently, `show-options -gv default-shell` can report `pwsh.exe` while the
setting is unusable. On the verified host, the first pane inherited
`powershell.exe`; later splits and windows fell back to `COMSPEC` and launched
`cmd.exe`. This is distinct from a missing configuration or a false
`USERPROFILE` guard.

The Windows profile's `rmux` wrapper handles only RMUX 0.10.0 and 0.11.0. It temporarily
prepends the running PowerShell's `$PSHOME` to PATH while the RMUX client is
attached, so the daemon inherits a direct path to the current `pwsh.exe`.
`$PSHOME` is resolved at runtime, which avoids persisting a username, package
version, installation channel, or machine-specific path. The outer shell's
PATH is restored after RMUX exits. A non-MSIX installation already present on
PATH remains valid, and Windows PowerShell 5.1 has no `$PSHOME\pwsh.exe`, so it
keeps the original fallback behavior.

An isolated RMUX 0.10.0 server verified that the initial pane, `split-window`,
and `new-window` all reported `pwsh.exe` after the wrapper exposed `$PSHOME`.
Without it, the same three paths reported `powershell.exe`, `cmd.exe`, and
`cmd.exe`. After an RMUX upgrade, repeat this comparison with and without the
PATH adjustment. Remove the version guard only if the new release accepts the
MSIX alias directly or provides another stable, non-versioned resolution path.

The bundled human-friendly configuration now documents a UTF-8-safe Windows
`copy-command` for `copy-pipe`. This configuration already uses
`copy-selection` with the `clipboard` client feature and `set-clipboard
external`, not `clip.exe` or `copy-pipe`, so adding that external PowerShell
pipeline would replace a working OSC 52 path without benefit. Keep
`copy-command` empty unless the copy binding is deliberately changed to
`copy-pipe`.

### PATH changes in a running session

On Windows, a new process normally inherits its parent's environment block.
In RMUX 0.10.0 an isolated server started without `C:\Program Files\7-Zip`
continued to omit it in new panes even after `set-environment` changed the
global and session PATH. An explicit `new-window -e PATH=...` reached that
window, but did not affect normal pane creation or shells already running.

The shared PowerShell profile refreshes PATH from the Windows machine and
user settings when an interactive RMUX shell starts and when its prompt
redraws. If the first shell has a stale PATH and no previous registry snapshot,
it starts from the registered PATH plus its current `$PSHOME`. The snapshot is
then inherited by child shells, so subsequent refreshes replace the previous
registered entries while retaining pane-local additions and Python venv's
saved deactivation PATH. A pane already open when the profile changes can
load it with `. $PROFILE` or start a new interactive `pwsh`.

After an RMUX upgrade, retest fresh and split panes using an isolated server
started with a stale PATH. Other shell types and direct launches from the
daemon still inherit the daemon environment. Restarting the daemon from a
fresh terminal refreshes that environment too.

### Retired 0.8 workarounds

RMUX 0.9.0 starts an explicitly selected interactive PowerShell as
`pwsh.exe -NoLogo -NoExit` without `-NoProfile`. An isolated initial pane,
CLI-created window, and split all loaded the linked profile and reported
`pwsh.exe` as the current command. Keep the Windows-only `default-shell`
setting so those creation paths select PowerShell instead of `cmd.exe`.

Consequently, the configuration no longer starts a second child PowerShell and
no longer repeats that wrapper in every binding. This avoids nested shells,
keeps process labels accurate, and lets RMUX own the interactive shell directly.

Sourcing a file does not erase an option that was removed from that file. When
upgrading a live 0.8 server, clear its saved wrapper once with
`rmux set-option -gu default-command` (or restart the server). The effective
0.9 default is then shown as `default-command ''`.

`default-terminal` is now applied to initial and subsequently created panes.
Set it to `xterm-256color`; this avoids the missing `tmux-256color` terminfo
failure previously seen in native Windows tools. Existing panes retain their
old environment, so validate this only in new panes on a fresh server. The old
PowerShell profile correction for RMUX 0.8 has been removed; a wrong `TERM`
must now expose a stale server or pane instead of being silently masked.

RMUX 0.9 accepts tmux's `send` alias and renders the copy selection overlay with
`mode-style`. RMUX 0.9.1 fixes the attached-client selection bug reported as
[Helvesec/rmux#125](https://github.com/Helvesec/rmux/issues/125). In 0.9.0,
keyboard `begin-selection` and `select-line` consumed
`active.mouse.current_event`, moved the real selection to the cached mouse
coordinate, and made the copied region differ from the keyboard cursor.

The 0.9.1 implementation carries an explicit `CopyModeCommandOrigin`.
`CopyModeCommandOrigin::NonMouse` supplies no mouse context, while applicable
mouse commands consume only their originating event. Its regression test
installs a cached mouse event and verifies direct `send-keys -X`, normal
`send-keys`, `send-keys -K`, and attached keyboard selection paths.

The 0.9.0 workaround used `clear-selection` followed by `selection-mode
char`/`line`. It avoided the bad dispatch path, but line mode selected only the
displayed row rather than expanding a soft-wrapped logical line. RMUX 0.9.1 can
use the native bindings again:

```tmux
bind-key -T copy-mode-vi v send -X begin-selection
bind-key -T copy-mode-vi V send -X select-line
```

An isolated 0.9.1 probe started at `(0,5)` and reported
`cursor=0,5|selection_start=0,5|selection_present=1` after `v`. The upstream
attached-client regression test provides the cached-mouse coverage that a
detached isolated server cannot reproduce by itself.

RMUX 0.9.1 also adds `pane-scrollbars` and `copy-mode-line-numbers`. Both
default to `off` and consume pane width when enabled (the line-number gutter is
at least four columns). Keep them at their defaults to match the shared tmux
configuration; they remain available as explicit user preferences.

### Bracketed paste and Neovim

RMUX 0.8 delivered a native Windows console paste as ordinary insert-mode key
input. In Markdown buffers, `plasticboy/vim-markdown` sets
`comments=b:>,b:*,b:+,b:-` and includes `r` in `formatoptions`, so Neovim
correctly treated every pasted newline as typed Enter and continued `*` list
markers. Clipboard contents, `"+p`, mappings, paste settings, and paste-related
autocommands were not the cause.

RMUX 0.9 fixes the missing protocol boundary in its Windows attach path. It
detects a multi-character `ReadConsoleInputW` paste burst and wraps the batch in
`ESC[200~` / `ESC[201~`, allowing Neovim's bracketed-paste handler to receive it
as a paste rather than typed text. RMUX 0.9.1 further preserves multiline
framing across short LF, Tab, and Backspace bursts and batches separated by
console key noise. RMUX 0.10.0 hardens fragmented reads, startup deferral,
Ctrl+Enter-shaped LF records, and final-sink delivery. The installed client was
verified as 0.10.0; start a fresh server after upgrading so it runs the same
implementation.

Do not remove `r` from Markdown `formatoptions` or enable Neovim's global
`paste` option as a workaround: both change editor behavior while leaving the
transport error unresolved. After future RMUX upgrades, re-test a real
Ctrl+Shift+V paste through a newly started isolated server. Automated
`paste-buffer -p` or `send-keys` tests do not exercise the same physical console
input path.

Related upstream history: [#92](https://github.com/Helvesec/rmux/issues/92) and
[#93](https://github.com/Helvesec/rmux/issues/93).

### Current-directory inheritance

RMUX cannot infer a running Windows ConPTY process's current directory by
itself. `others/powershell/profile.ps1` emits OSC 7 with `$PWD` on each prompt
redraw; RMUX consumes it and updates `#{pane_current_path}`. Keep both that
profile integration and `-c "#{pane_current_path}"` in creation bindings.

Test the entire chain: change directory, let the prompt redraw, create a split,
and inspect `$PWD` in the child. Reading the binding alone is insufficient.

### Cursor shape ownership

Windows Terminal may define a bar as its profile default, but PSReadLine's Vi
mode handler is the immediate owner of the interactive PowerShell cursor after
the prompt starts. PSReadLine begins in Insert mode, so its normal `ESC[6 q`
sequence changes the cursor to a steady bar even when the outer terminal or
Alacritty is configured for a block.

RMUX 0.9.1 and 0.10.0 parse DECSCUSR and store each pane's cursor style, but the
0.10.0 Windows client auto-detects only `sync`, `bpaste`, `mouse`, `clipboard`,
and `title`. The attached client therefore still lacks the `cstyle` feature.
Its outer `TERM` is also empty, and in 0.9.1/0.10.0
`apply_terminal_feature_options` returns before matching `.rmux.conf`
`terminal-features` entries.

RMUX 0.11.0 still omits `cstyle` from auto-detection, but lets wildcard-only
`terminal-features` entries match the empty `TERM`. `.rmux.conf` therefore
sets `terminal-features[50]` to `*:cstyle` behind the `USERPROFILE` guard; RMUX then uses its built-in
`Ss`/`Se` templates to relay the pane's recorded cursor style to Windows
Terminal. This replaced the earlier profile wrapper that added `-T cstyle` for
0.9.1 and 0.10.0 only; those versions are no longer handled. Verify with
`rmux list-clients -F '#{client_termfeatures}'` on a server started with the
current config: an attached Windows Terminal client must include `cstyle`.
A server started before the entry was added needs `source-file` or a restart.

For RMUX panes, keep both PSReadLine Vi modes on `ESC[2 q` (steady block).
Neovim owns the cursor while it is active: `guicursor` explicitly uses a block
for Normal/Visual/Command modes and a blinking `ver25` bar for
Insert/Command-line Insert/Visual Select modes. This division keeps the shell
cursor a block, gives Insert mode a distinct bar, and lets the next PowerShell
prompt restore the shell cursor after Neovim exits. Do not change the global
Windows Terminal cursor shape just to fix RMUX; that would affect unrelated
profiles and tabs.

The scope guards are part of the workaround: keep the PSReadLine override and
Neovim `guicursor` assignment limited to Windows RMUX panes. Non-RMUX
PowerShell must retain its original Vi-mode handler, and non-RMUX Neovim must
retain its default `guicursor`. Editing the files does not revert state already
loaded by a running shell or Neovim process; restart that process (or explicitly
reset its option) before treating the old cursor shape as evidence about the
new guards.

### Ctrl+D remains provisional

The root-table `C-d` binding that sends raw `0x04` is retained only when
`USERPROFILE` marks a native Windows server. An isolated 0.9
`send-keys C-d` probe did not close an empty PowerShell pane, but that command
uses the server key path and cannot prove how a physical console Ctrl+D is
forwarded. Remove this workaround only after a real attached-client test; do
not infer success from `list-keys` or `send-keys` alone.

RMUX 0.10.0 includes upstream Windows tests for attached and raw-console Ctrl+D,
but this host currently has no `cargo` or `rustc` on PATH, so those physical
ConPTY tests were not run against the installed build. Keep the binding until a
real attached-client test exercises the same path.

### Pane process label

Use `#{pane_current_command}`, not `#{pane_title}`, for pane borders. PowerShell
and Oh My Posh may set the title to a path, host name, or dynamic text.

## Verification checklist

Always use a unique socket so stale options, an older daemon, or old pane
environments cannot create a false result:

```powershell
$socket = "profile-test-$PID"
rmux -L $socket -f .\home_k\.rmux.conf new-session -d -s audit
# Run focused display-message, send-keys, split-window, and capture-pane checks.
rmux -L $socket kill-server
```

Verify:

1. `rmux -V`, the client executable, and daemon process all report the
   installed version, and `rmux capabilities --human` reports the expected
   detached wire version (9 for 0.11.0, 8 for 0.10.0).
2. A new shell reports `TERM=xterm-256color`, loads the linked profile, and has
   `pane_current_command=pwsh.exe` without a nested child shell.
3. CLI and bound window/split creation load the profile and preserve the parent
   directory after an OSC 7 prompt redraw.
4. `list-keys -T copy-mode-vi` shows native `begin-selection`/`select-line` for
   `v`/`V`, plus direct `send -X` bindings for `Ctrl+v` and `y`. With the mouse
   at a different location, a real attached `v` selection must start at the
   keyboard copy cursor and be painted with `mode-style`.
5. A real Ctrl+Shift+V paste into a Markdown Neovim buffer reaches bracketed
   paste and does not add list markers. Do not substitute `send-keys` for this
   physical-console test.
6. Test physical Ctrl+D before removing its compatibility binding.
7. In a fresh RMUX pane, confirm that both PSReadLine Vi modes use a steady
   block. Start Neovim and confirm Normal mode is a block, Insert mode is a
   blinking vertical bar, and the shell returns to a block after Neovim exits.
8. Reload the live config only after the isolated checks:

   ```powershell
   rmux source-file (Join-Path $HOME ".rmux.conf")
   ```

9. Run `git diff --check`.

## Upgrade procedure

1. Read the upstream changelog for Windows ConPTY input, shell startup,
   `default-command`, cwd/OSC 7, copy-mode rendering, and key forwarding.
2. Restart long-running servers. Detached RPC wire versions differ between
   releases (0.9.x: 5, 0.10.0: 8, 0.11.0: 9) and clients reject older daemons.
3. Run the checklist with a fresh isolated socket before touching the live
   server.
4. Remove a workaround only when a test exercises the same input or rendering
   path as the original failure.
5. Update this document and `home_k/.rmux.conf` together.
