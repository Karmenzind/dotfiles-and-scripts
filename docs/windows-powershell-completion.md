# PowerShell completion strategies

The shared PowerShell profile supports three mutually exclusive completion
strategies. The default is `psc` when no preference has been saved.

```powershell
Switch-Completion native
Switch-Completion psc
Switch-Completion carapace
```

`Switch-Completion` only persists the requested mode. Open a new PowerShell
session to activate it. Running the command without an argument shows the mode
active in the current session and the mode configured for new sessions.

The preference is stored in a marked block in `~/.pwsh-profile.local.ps1` so it
stays machine-specific and preserves unrelated local profile content.

All three modes keep PSReadLine history predictions enabled in `InlineView`,
with inline prediction text rendered in dark gray.

## Mode behavior

- `native` uses PSReadLine's built-in `MenuComplete` handler without loading
  PSCompletions or Carapace.
- `psc` imports PSCompletions after PSReadLine has configured Vi mode, then
  installs the PSCompletions custom Tab handler.
- `carapace` evaluates `carapace _carapace`, then uses PSReadLine
  `MenuComplete`, as required by Carapace's PowerShell integration.

Carapace 1.7.3 was verified on Windows. Its generated PowerShell integration
registers native argument completers for each supported command, and PowerShell
does not expose a supported way to unregister those completers. For that
reason, completion providers are selected only while a new shell is starting;
do not change the active provider in place. Re-test the generated integration
and the new-session boundary after Carapace or PSReadLine upgrades.

## Carapace and Windows-style paths

Carapace 1.7.3 and 1.8.5 (both verified on Windows, 2026-12-01) return no
file candidates for Windows-style paths: `D:\Cac`, `.\sc`, `scripts\te`, and
`~\.con` all yield an empty list, while the forward-slash forms such as
`D:/Cac` and `./sc` work. The generated completer then returns `""`, which
deliberately blocks PowerShell's own file completion, so Tab does nothing for
any carapace-covered command (`nvim`, `git add`, and so on).

`__getCarapaceInitScript` in the profile rewrites that one line of the
generated script so an empty carapace answer falls back to
`[CompletionCompleters]::CompleteFilename($wordToComplete)`. Carapace results
still win whenever it returns any candidates. If a carapace upgrade changes
that line, the profile warns at startup and the fallback is not applied.
Re-test `carapace nvim powershell nvim 'D:\Cac'` after upgrades and remove the
rewrite once carapace returns candidates for backslash paths.
