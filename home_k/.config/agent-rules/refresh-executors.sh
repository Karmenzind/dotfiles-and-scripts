#!/usr/bin/env bash
# Executor-model cache refresh — run BY THE AGENT, at most once per calendar
# day (lazy, on use). Deliberately NOT a cron job (developer instruction,
# 2026-08-29).
# The script is shared through ~/.config/agent-rules; the cache it writes,
# ~/.config/agent-runtime/, belongs to each machine and is never committed
# (developer decision, 2026-12-04). On Windows, run it from Git Bash.
# Explicit PATH, no interactive tools; failures leave the previous cache
# intact (each section only replaces its output on success).
set -u
export PATH="$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"

DIR="$HOME/.config/agent-runtime"
mkdir -p "$DIR"
STAMP="$(date -u +%Y-%m-%dT%H:%M:%SZ)"

# --- Cursor: full list (never the truncated short-list commands) -------------
if agent --list-models > "$DIR/cursor-models.txt.tmp" 2>/dev/null \
   && grep -q " - " "$DIR/cursor-models.txt.tmp"; then
  mv "$DIR/cursor-models.txt.tmp" "$DIR/cursor-models.txt"
else
  rm -f "$DIR/cursor-models.txt.tmp"
fi

# --- Codex: official CLI models doc (no CLI enumeration exists) --------------
CODEX_DOC_URL="https://learn.chatgpt.com/docs/models?surface=cli"
if curl -sL --max-time 30 "$CODEX_DOC_URL" -o "$DIR/codex-models-page.html.tmp" \
   && grep -qE "gpt-[0-9]" "$DIR/codex-models-page.html.tmp"; then
  mv "$DIR/codex-models-page.html.tmp" "$DIR/codex-models-page.html"
  # Extract candidate model ids; raw snapshot above remains the authority.
  grep -oE 'gpt-[0-9][0-9a-z.-]*' "$DIR/codex-models-page.html" \
    | grep -vE '\.(jpg|jpeg|png|webp|svg|gif)$' | sed 's/\.$//' \
    | grep -vE 'retirement|-and-' \
    | sort -u > "$DIR/codex-models.txt"
else
  rm -f "$DIR/codex-models-page.html.tmp"
fi

# --- Assemble executors.json --------------------------------------------------
PY_BIN="$(command -v python3 || command -v python)"
"$PY_BIN" - "$STAMP" "$DIR" <<'PY'
import json, subprocess, sys, pathlib, re
stamp, d = sys.argv[1], pathlib.Path(sys.argv[2])

def lines(p):
    f = d / p
    return [l.strip() for l in f.read_text().splitlines() if l.strip()] if f.exists() else []

cursor_models = [l.split(" - ")[0].strip() for l in lines("cursor-models.txt") if " - " in l]
codex_models = lines("codex-models.txt")

def ver(cmd):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=20).stdout.strip()
    except Exception:
        return "unknown"

data = {
    "refreshed_at": stamp,
    "refreshed_by": "refresh-executors.sh (agent-invoked, max once/day)",
    "cursor-agent": {
        "version": ver(["cursor-agent", "--version"]),
        "enumerated_via": "agent --list-models",
        "models": cursor_models,
        "account_constraints": [],
        "standing_rules": ["never -fast serving variants: more expensive; only exception is explicit user request (agent-rules/orchestration.md)"],
    },
    "codex": {
        "version": ver(["codex", "--version"]),
        "enumerated_via": "https://learn.chatgpt.com/docs/models?surface=cli (daily snapshot: codex-models-page.html)",
        "models": codex_models,
        "note": "no CLI enumeration subcommand; pin explicitly via -m",
    },
    "claude": {
        "models": "harness built-ins; no shell enumeration",
    },
}
(d / "executors.json").write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
print(f"executors.json refreshed at {stamp}: cursor={len(cursor_models)} codex={len(codex_models)}")
PY
