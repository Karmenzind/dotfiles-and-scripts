# AGENTS.md

## Working agreements

- Prefer the host shell for agent commands: `bash` (or the user's login shell) on Linux/macOS; `pwsh -NoProfile` on Windows or when running PowerShell scripts (`.ps1`). Do not wrap simple Unix commands in `pwsh`.
- Prefer `rg`/`rg --files` for repository searches.
- Prefer `pnpm` for Node.js package management.
- Ask before adding new production dependencies.
- Persist non-obvious compatibility findings, risks, rejected approaches, and verified workarounds before finishing a task so a fresh agent does not repeat the same investigation. Keep durable rules in `AGENTS.md`; put version-specific symptoms, causes, limitations, test evidence, and upgrade/revisit plans in a focused document linked from `AGENTS.md`.
- Update or remove persisted guidance when the corresponding implementation or upstream behavior changes. Do not leave stale workarounds documented as current facts.
- Write agent rules in English by default. This covers `home_k/.config/agent-rules/`, `home_k/.claude/CLAUDE.md`, `home_k/.codex/AGENTS.md`, and this file.

## Agent rules

- `home_k/.config/agent-rules/` holds the shared, agent-agnostic personal rule set, symlinked to `~/.config/agent-rules/`. It is listed in `SYMLINK_AS_DIR` so the whole directory is linked as one unit.
- `home_k/.claude/CLAUDE.md` and `home_k/.codex/AGENTS.md` are entry points only. They point at the shared rules and carry nothing but genuinely agent-specific mechanics; anything applying to more than one agent belongs in `agent-rules/`.
- Keep the rule files listed explicitly in `symlink.py`'s common `TO_SYNC`. Only the Linux branch walks the whole `home_k` tree; Windows and macOS sync an explicit set, so an unlisted file is silently skipped there.
- This repository is public. Never record the actual content of work or employer projects here (names, business concepts, versions, identifiers, paths); rules about how to treat work projects are fine. See "Content boundary" in `home_k/.config/agent-rules/AGENTS.md`.

## Windows setup

- `install.ps1` is the Windows environment setup entrypoint.
- `scripts/setup.ps1` was intentionally removed; do not recreate it.
- Keep installer output in English. Emoji and colored `Write-Host` output are acceptable for readability.
- Prefer `winget` for software installation, and use Chocolatey only as a fallback for packages that are unavailable or unreliable in `winget`.
- Exception: RMUX is installed with Chocolatey (`rmux`), which needs an elevated session. `install.ps1` warns when the old winget `Helvesec.RMUX` copy is still installed, because it can shadow the Chocolatey one on PATH.
- Manage Node.js with `fnm`; do not install Node.js through Chocolatey, winget Node packages, npm, or nvm.
- Enable pnpm through `corepack`; do not install pnpm as a standalone package.
- Manage Codex CLI installation and updates on Windows with the official
  `https://chatgpt.com/codex/install.ps1` script and `CODEX_NON_INTERACTIVE=1`.
  Run official CLI installers in a child PowerShell process so their `exit`
  statements and environment changes do not affect the parent installer.
  Keep the Codex GUI app on `winget`/Microsoft Store ID `9PLM9XGG6VKS`.
- Include Codex CLI, Cursor Agent CLI, Claude Code CLI, and usql in development
  setup. Use the vendors' native installers for the AI CLIs, not npm/pnpm.
- Install usql through the upstream Homebrew tap on macOS, `usql-bin` on Arch,
  and the verified upstream release helper elsewhere. See
  `docs/development-cli-installers.md` for package availability and verification.
- Manage Python CLI tools with `uv tool`; do not add `pip install` or conda-based setup paths.

## Unix shell setup

- `install.sh` is the Unix-like setup entrypoint and delegates package installs to `scripts/install_apps.sh` and Vim setup to `scripts/setup_vim.sh`.
- Keep macOS support on Homebrew (`brew`) for formulae and casks.
- Install Codex CLI, Cursor Agent CLI, and Claude Code CLI with their official
  standalone shell installers. Keep Codex on `https://chatgpt.com/codex/install.sh`;
  do not install it with npm, pnpm, or Homebrew.
- Keep Node.js setup on `fnm`, then enable pnpm through `corepack`.
- Use `pnpm` for JavaScript CLI tools such as prettier, eslint, sqlint, and pg-formatter.
- Use `uv tool` for Python CLI tools such as black, isort, autoflake, ruff, pgcli, and markdown-live-preview.
- Do not reintroduce conda, nvm, distro npm installs, or `pip install` setup paths.
- Keep `home_k/.config/shrc.ext` project environment activation tied to every successful directory change; `pj` changes directories internally, so a one-shot shell-initialization guard prevents project environment activation. Track Python, SDKMAN, fnm, and rbenv state separately so unchanged configurations are not reapplied and manually selected environments are not cleared as though the hook owned them. See `docs/unix-project-environments.md`.
- Keep zsh-only plugin initialization, options, and completion functions in `home_k/.zshrc`; repository-owned logic in `home_k/.config/shrc.ext` must remain directly sourceable by bash without parsing zsh integration code. See `docs/unix-shell-config.md`.
- Expose Unix GVM through a lazy `gvm` wrapper that loads the real implementation only when invoked from a directory directly containing `go.mod`; do not source GVM globally (including via `~/.bashrc`) or from directory-change hooks. After a deliberate load, remove GVM's `cd` override so Claude Code snapshots cannot retain `cd` without `_encode`/`_decode`. See `docs/unix-project-environments.md`.
- Keep fish configuration in `home_k/.config/fish/`. Track only `config.fish`, `fish_plugins`, and `conf.d/kz_*.fish`; leave `functions/`, `completions/`, and `themes/` to fisher. `fisher update` copies plugin files into those directories and follows symlinked destinations, so any tracked file sharing a plugin's filename would be overwritten inside the repository. See `docs/unix-fish.md`.
- Do not make `home_k/.config/fish` a directory symlink in `symlink.py`, and do not source `home_k/.config/shrc.ext` from fish. fish re-implements the shared layer; only `~/.config/shrc.ext.local` is shared, through `edc/bass`.
- Do not enable SDKMAN's global `sdkman_auto_env`. It is a single switch that also registers a `chpwd` hook in zsh, which would run alongside `__sync_sdkman_env`. fish implements its own equivalent hook instead. See `docs/unix-project-environments.md`.
- Prefer fish-native features and maintained fisher plugins over hand-written fish script. The Python `.venv` hook, the SDKMAN hook, and `pj` are the only deliberate exceptions. fish 4.x is required; `fzf.fish` and `pure` have both dropped fish 3.x.

- Keep i3 startup ordered through `post_start.sh`, and preserve shared Sway
  services outside X11-only guards. See `docs/unix-i3-session.md` for include
  scoping, service lifecycle, lock fallback, and Polybar verification.
- For Lazy Git object permission errors on Linux, inspect the actual plugin
  root and child ownership before changing Neovim configuration. See
  `docs/nvim-plugin-permissions.md` for the verified root-owned plugin incident.

## macOS maintenance

- Read `docs/macos-custom-cleanup.md` before changing the periodic custom macOS
  cleanup or its LaunchAgent. Keep rules that Mole and general macOS maintenance
  cannot cover in the shared script, with narrowly bounded roots. Xcode archives
  use filesystem creation time; iOS DeviceSupport directories use filesystem
  access time, which depends on the data volume continuing to track atime.

## PowerShell profile

- `others/powershell/profile.ps1` should contain pwsh runtime behavior only.
- Do not put environment installation logic in the profile.
- Initialize `fnm` synchronously in the profile. `fnm env` only affects the process that evaluates it, so running it from `install.ps1` does not make Node.js available in future pwsh sessions.
- Keep `.nvmrc` handling on `fnm use`.
- Do not reintroduce conda, npm, pip, nvm, Chocolatey profile initialization, or module installation helpers into the profile.
- The live PowerShell 7 current-user/current-host profile is expected to be a symlink to `others/powershell/profile.ps1`; do not replace it with a generated or injected regular file.
- Keep Coreutils' generated PowerShell integration outside the repository profile. Refresh it with `scripts/windows/Update-CoreutilsPowerShellFragment.ps1`; the profile may load the external fragment but Coreutils must not inject generated code into the symlink target.
- Keep machine-specific PowerShell settings outside the repository in `~/.pwsh-profile.local.ps1`; the shared profile loads that file when present.
- Preserve the lean startup split: interactive essentials load synchronously and optional modules load through `PowerShell.OnIdle`. Use `PROFILE_TRACE=1` when measuring changes.
- Keep shell completion strategy selection on new-session boundaries. `Switch-Completion` persists `native`, `psc`, or `carapace` in the marked block in `~/.pwsh-profile.local.ps1`; do not hot-switch providers in a running shell. See `docs/windows-powershell-completion.md`.
- Go project activation uses `gvm --format=powershell --no-install`. Search upward for `.gvmrc`, `.go-version`, `go.version`, `.tool-versions`, `go.work`, and `go.mod` in that priority order; prefer a `toolchain go...` directive over `go ...`. Parse `.gvmrc` as data and never execute it. Do not let profile-driven directory changes install or download Go versions.

## RMUX

- Whenever changing tmux-related configuration, scripts, or integrations,
  evaluate RMUX compatibility as well; apply the same check to tmux when
  changing RMUX-related behavior. Verify equivalent behavior on both where
  supported, and document any intentional differences or unsupported features.
- Read `docs/rmux.md` and `docs/windows-rmux.md` before changing RMUX, tmux, PowerShell prompt integration, or Windows pane creation behavior.
- Keep `home_k/.rmux.conf` portable across native Linux, macOS, and Windows. Match the shared tmux key bindings and user-visible behavior wherever RMUX supports them.
- Keep `home_k/.rmux.conf` standalone. Do not source the full `home_k/.tmux.conf`: even when RMUX parses its syntax, that file contains Unix-only TPM plugins, shell jobs, clipboard commands, and terminal assumptions.
- Let RMUX select the native default shell on Unix. Set `default-shell` to
  `pwsh.exe` only within runtime `if-shell -F '#{USERPROFILE}'` on Windows so
  split panes do not fall back to `cmd.exe`. Use `USERPROFILE` only as the
  native Windows condition, not as a portable home path; RMUX 0.10.0 evaluates
  parse-time `%if` before importing that environment value.
- Keep the reload binding on `source-file ~/.rmux.conf`. Do not pass
  `#{config_files}` to one `source-file` command: it expands to a comma-separated
  list and RMUX treats the whole list as one literal path when multiple config
  files were loaded.
- Treat RMUX workarounds as version-scoped. Re-test them against a fresh isolated RMUX server after upgrades before removing or simplifying them.

## Cross-platform configuration

- Before judging whether a repository configuration or script is used, inspect
  `symlink.py`'s apply logic for the relevant platform: `TO_SYNC`, `PATH_MAP`,
  `SYMLINK_AS_DIR`, exclusions, and direct-file versus directory-walk behavior.
  A source may be deployed under a different link name or location. Trace the
  actual destination and its include/import chain, resolve live symlinks, and
  check effective runtime settings when available. Do not infer that a file is
  unused from its repository name or a missing same-named reference, and do not
  assume that a declared mapping is honored by every apply branch.
  See `docs/alacritty-config-review.md` for the verified Alacritty example and
  version-scoped review findings.
- Keep the explicit `PingFang SC` fallback in the shared Ghostty config: relying
  on automatic CJK fallback produced wrong (valid but mismatched) Chinese glyphs
  on macOS. See `docs/ghostty-cjk-glyphs.md`.
- Treat configuration files shared by macOS, Linux, and Windows as cross-platform by default, including `home_k/.tmux.conf`. Consider compatibility with all three platforms whenever changing shared configuration.
- Keep Neovim Markdown preview servers listening on `0.0.0.0`, and keep every user-facing or browser-opened preview URL on the detected LAN IP. Do not change those URLs to `localhost`, `127.0.0.1`, or `0.0.0.0`. If a preview is running, the picker must ask for y/n before stopping it; declining preserves it and cancels the new launch. After confirmation, start a fresh preview; do not re-enable mdkite takeover or reuse an existing server. Stop remote mdkite through its Neovim RPC API, never by killing the editor. See `docs/nvim-markdown-preview.md`.
- Keep the unresolved Windows `fzf.vim`/ripgrep investigation version-scoped and compare environments before adding a workaround. See `docs/windows-nvim-fzf.md`.
- Neovim fzf tmux popups require a live matching pane, not just an inherited
  `TMUX` variable or a working `tmux -V`. Fall back to the editor float when the
  pane is unavailable. See `docs/nvim-fzf.md` for the verified stale-socket case.
- For Neovim pane completion errors in a multiplexer, compare the client used by
  `cmp-tmux` with the server identified by `TMUX`. See
  `docs/nvim-cmp-tmux.md` for the verified RMUX case.
- Keep Neovim startup theme selection on the native seeded `rand()` generator;
  unseeded LuaJIT `math.random()` repeats across fresh processes. Preserve
  explicit theme overrides. See `docs/nvim-colors.md` for the verified finding.
- Keep Neovim light mode (`MY_VIM_MODE=light`) free of mappings and setup calls
  that need plugins it disables, and test both modes when changing plugin
  conditions. See `docs/nvim-light-mode.md`.
- For Windows Neovim gopls installation failures, compare the effective Go executable and GOROOT before changing version selection. See `docs/windows-nvim-gopls.md` for the verified stale-GOROOT failure.
- Keep the shared agent instructions in `home_k/.codex/AGENTS.md` and `home_k/.claude/CLAUDE.md`, and list both explicitly in `symlink.py`. See the "Agent rules" section above.
- Keep shared settings in one common file when platform differences are small, and isolate platform-specific behavior with guarded sections or included/imported macOS, Linux, and Windows fragments when the configuration format supports it.
- Split out a platform- or tool-specific configuration when its behavior differs substantially or compatibility conditionals would make the shared configuration hard to understand or unreliable.
- `home_k/.rmux.conf` is the standalone cross-platform RMUX configuration. Keep behavior aligned with `home_k/.tmux.conf`, but do not force syntax-level sharing when RMUX compatibility is unreliable.

## Verification

- For installer changes, verify the no-install path with:

  ```powershell
  pwsh -NoProfile -File .\install.ps1 -Action q
  ```

- For profile changes, verify it can be loaded with:

  ```powershell
  . .\others\powershell\profile.ps1
  ```

- Run a focused cleanup search when touching Windows setup/profile logic:

  ```powershell
  rg -n 'conda|npm install|pip install|\bnvm\b|__installMyModules|__setupPsc|scripts/setup.ps1|setup.ps1' others\powershell\profile.ps1 install.ps1 README.md README_CN.md
  ```

- Run whitespace checks before finishing:

  ```powershell
  git diff --check
  ```

- For RMUX changes, run the isolated-server checks documented in `docs/windows-rmux.md`; do not validate only against a long-running server with stale options or pane environments.
