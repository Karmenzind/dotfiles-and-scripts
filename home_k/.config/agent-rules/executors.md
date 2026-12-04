# Executor Discovery

Current executor capabilities are stored outside this rule repository as runtime state.

Cache: `~/.config/agent-runtime/executors.json`, written by
`~/.config/agent-rules/refresh-executors.sh` (this directory; on Windows run it
from Git Bash). The script is shared; the cache directory is per machine and is
never committed. Refresh policy: **at most one
fetch per calendar day, performed lazily by the agent that needs it** — no
cron/scheduled job (developer instruction, 2026-08-29).

Before planning work that may delegate to another Executor:

1. read the capability cache and check `refreshed_at`;
2. same calendar day → use as-is; older or missing → run the refresh script once;
3. refresh immediately when actual behavior contradicts cached metadata,
   regardless of the date.

What `refresh-executors.sh` does (no arguments; each step replaces its output
only on success, so a failed refresh leaves the previous cache intact — check
`refreshed_at` before trusting it):

- `agent --list-models` (the full list) → `cursor-models.txt`;
- the official Codex CLI models page
  `https://learn.chatgpt.com/docs/models?surface=cli` → `codex-models-page.html`
  snapshot; ids matched by regex → `codex-models.txt`. These are candidates
  only: page link slugs and duplicate spellings slip through, so confirm an id
  with `codex exec -m <id> -s read-only` before dispatching;
- assembles `executors.json`: `refreshed_at`, versions, model lists,
  `account_constraints` (always written empty — an empty list means nothing is
  recorded, not that nothing applies) and the standing constraints.

The full procedure, per-executor commands, and failure catalogue live in
the engineering playbook repository, in
`skills/executor-model-discovery.md`; follow that skill when dispatching.

Do not hard-code current model lists into this file.

Capability discovery and calibration evidence are separate concerns.

## Enumerating models

Use the command that returns the executor's complete model list, not whichever
subcommand is shortest.

For `cursor-agent`, always use `agent --list-models`. Do not use
`agent models`: it prints a **truncated short list** that omits many
models. The difference is measured, not assumed — in the short list the
`cursor-` prefix retains only a single fast model, while `--list-models` also
returns the low / medium / high / xhigh tiers of the same family and their
non-fast variants.

**Concluding that a model "does not exist" from a truncated list produces wrong
answers.** When an expected model appears to be missing, re-enumerate with the
full-list command before reporting it as unavailable.
