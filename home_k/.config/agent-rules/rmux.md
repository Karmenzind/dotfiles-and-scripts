# RMUX — Programmable Terminal Management

RMUX is available as a programmable terminal multiplexer for agent-driven terminal automation. Proactively leverage its capabilities when they improve execution reliability, observability, concurrency, or context efficiency.

## When to use it

RMUX is not a way to take a screenshot of a terminal. Its value for an agent is
that the daemon answers structured questions about a running terminal: wait
until this text appears, give me the screen as JSON, is this text visible, did
this pane exit and with what status. The orchestrator can therefore see where
long work has got to, and type into it, while it is still running.

**Start the work in an RMUX session when any of these holds:**

- an executor task (Claude Code, Codex, Cursor, or another coding agent)
  expected to run longer than about 10 minutes;
- a test run, build, or other command expected to run longer than about 10
  minutes;
- work whose progress needs to be looked at before it finishes, or that may
  need a follow-up instruction or a human taking over midway;
- an interactive CLI tool, a development server, or any process that must
  outlive the shell call that started it.

When the duration is unknown, treat it as long. A full test suite, a first
build, and an executor asked to "implement and run all checks" are long unless
there is evidence otherwise.

**Dispatching an executor is not a "non-interactive task".** An executor that
writes code and returns a report still needs to be observable while it works.
The exception below is about short commands, not about whether anyone types
into the process.

**Exception.** A command that finishes within a few minutes and does not need
to be looked at midway runs through the ordinary shell or the tool's native
headless interface. Do not wrap such a command in RMUX.

Why (2026-12-04): an orchestrator dispatched an implementation task through
its harness's built-in subagent. The task's full test run then stalled for
more than 25 minutes. The orchestrator could only wait for the report or read
process tables; it could not see which test the run had stopped in, and could
not send it a message. The earlier wording of this file allowed that choice:
its exception for "simple or non-interactive tasks" could be read to cover any
executor that works without prompts.

## How to drive a session

Checked on rmux 0.11.0 (2026-12-04) by running each command against a throwaway
socket, unless a line says otherwise. Flags change between versions: confirm
with `rmux --help` and `rmux <command> --help` on the installed version before
relying on one. `rmux list-commands send-keys` prints only the tmux-compatible
flags and omits the `--wait*` ones, which nevertheless work.

- **Name what you start.** One session per run, one pane per executor or long
  command, each with a fixed title (`select-pane -T <title>`). Find it again
  with `find-panes --title <title> --json` (also `--title-prefix`,
  `--current-command`, `--cwd`) instead of remembering pane ids.
- **Wait on an event, not on a clock.** No `sleep` loops.
  - `send-keys -t T --wait-next-text TEXT --timeout D -- <keys> Enter` sends
    and waits in one call. `--` before the keys is required with any `--wait*`
    flag.
  - `wait-pane -t T --next-text TEXT --timeout D --json` waits on a pane that
    is already running. Exit status 0 with `"ok":true` on a match; exit status
    1 with `"error":"timeout"` otherwise.
- **Make the completion signal explicit, and keep it out of the command
  text.** Text waits read raw terminal output, which includes the shell
  echoing the command. `--wait-next-text 'EXIT='` on a command containing
  `echo "EXIT=$?"` returned after 0.03 s, on the echo, while the command still
  had three seconds to run. Print a marker whose literal text is not in the
  command line (for example a value the shell computes, as in
  `echo DONE_$((3+4)) rc=$?`), or signal a channel with `rmux wait-for -S`.
- **Make a headless executor print its progress as it works.** Running an
  executor in RMUX makes it observable only if the executor writes something
  while it works. `cursor-agent -p` with the default `--output-format text`
  prints nothing until it finishes, then prints only the final answer: on
  2026-12-05 a 22-minute Cursor review left its pane and `tee` log empty the
  whole time, so the orchestrator could only see that the process was alive.
  Pass `--output-format stream-json` to `cursor-agent -p` and to `claude -p`
  (Claude also needs `--verbose` for it), and tee that to a log. `codex exec`
  already prints its progress; add `--json` when you want machine-readable
  events. Read the tail of the log to see progress, and take the final report
  from the last `result` event.
- **Quiet is not done.** `--wait quiet` returned after 0.5 s during a silent
  `sleep 3`. A test that hangs is quiet too. Use quiet only to let a prompt or
  screen settle, never as the completion signal for long work.
- **Read state as data.** `pane-snapshot -t T --json` returns `lines`, `text`,
  `cursor`, and a `revision` that increases with output, so two snapshots show
  whether anything new was printed. `expect-pane -t T --get-by-text X
  --visible|--hidden|--count N --json` asserts on the screen (exit status 0 or
  1, matches with row and column); `locator` returns the matches without
  asserting. `stream-pane --lines` follows output line by line.
- **One-shot panes.** `collect-pane-output -t T --until-pane-exit --max-bytes N
  --json` returns the output and a `pane_exit` object. It reported
  `exit_status: 3` correctly for a pane that ran for a second. On 0.10.0 a
  command that ended almost immediately came back as `exit_status: null,
  "stale": true` (reported by another session, not re-checked on 0.11.0), so
  check `stale` and still print the exit code from the command itself.
- **Always set `--timeout`.** A timeout is a finding to investigate (look at
  the snapshot), not a reason to kill the pane.
- **Clean up per dispatch, not at the end of the orchestration.** Each
  executor session serves one dispatch. Kill it as soon as you have read its
  result, that is, once its report and log are saved to files (`tee`, `-o`)
  and the work is committed or recorded. An orchestration runs for hours, so
  "when the run ends" leaves a finished pane open for most of it. On
  2026-12-05 one run still had five finished task panes open when the
  developer asked why.
  - A follow-up round does not need the old pane: Codex resumes from its
    session id, and `claude -p` starts again from a brief. Start a new
    session for it.
  - Keep a session only when you will type into it again: an interactive
    Claude, a teammate, or a server you still need. Say in the dispatch record
    that it is kept and why, and kill it when that reason ends.
  - Write the output to a file before killing: the pane's scrollback goes with
    it.
  - Kill only sessions you created. Give them a task prefix (`k210-k3`) so
    they can be told apart. A session started by another agent belongs to that
    agent: tell it instead.
  - Before you report progress, and before you end your turn, run
    `rmux list-sessions` and kill your finished ones.
  - `with-session NAME --kill-on-owner-exit -- <command>` removed an existing
    session when its command ended. Use it for one-shot commands whose output
    goes to a file.
- Encapsulate repeated interactions in a script or the RMUX SDK when that
  saves tool calls. The SDK was not exercised here.

### Dispatching a command-line executor (used 2026-12-05)

The sequence that worked for one Codex implementation task, its review-fix
round, a Claude read-only review and a Claude frontend task, all in zsh:

```sh
rmux new-session -d -s t9 -c <worktree>
rmux select-pane -t t9 -T t9-codex
rmux send-keys -t t9 -- "codex exec -m <model> -c model_reasoning_effort=<effort> -s workspace-write \"\$(cat <brief>)\" < /dev/null 2>&1 | tee <log>; echo DONE_\$((40+2)) rc=\${pipestatus[1]}" Enter
rmux wait-pane -t t9 --next-text DONE_42 --timeout 60m --json   # in the background, right away
```

- **Pass the brief from a file** with `"$(cat brief)"`. The command line
  stays short, and nothing in the brief can be mistaken for the marker.
- **Never use a word from the brief as the completion marker.** `codex exec`
  prints the whole prompt when it starts, so a marker the brief asks the
  executor to print appears on screen at once. Use a marker the shell computes
  after the executor exits (`DONE_$((40+2))`).
- **Take the executor's own exit status through `tee`.** zsh:
  `${pipestatus[1]}`; bash: `${PIPESTATUS[0]}`. `$?` is `tee`'s.
- **Start the wait before the marker can appear.** `--next-text` only matches
  output printed after the wait starts. Run it in the background right after
  `send-keys`; one notification arrives when the run ends.
- **Keep a full log with `tee`.** The pane holds only the latest screen; the
  log is what to grep for the executor's session id, refused commands and the
  final report.
- **Look in midway** with `pane-snapshot --json` (the last lines). One look
  during this run showed the executor's commands being refused by its sandbox;
  without it, that would only have surfaced in the final report.
- **Send a follow-up round to the same executor** in the same pane, so its
  context is kept: `codex exec resume <session id> "<fix brief>"` (the id is
  printed at the start of the run, `session id: …`); `claude -p --continue
  "<fix brief>"` from the same working directory.
- **Executor sandbox limits** (Codex cannot commit in a linked worktree or
  reach a local test database) are team rules: playbook
  `workspaces/agent-execution.md`, "Verify availability before dispatch".
- **Clean up** the sessions and any throwaway containers (for example a test
  database started with `docker run --rm`) when the task is merged.

#### Seeing a Claude executor's progress

`codex exec` prints each command and its output as it works, so the pane shows
where it is. `claude -p` with its default text output prints nothing until the
final report: during the T9b run (2026-12-05) the pane held only a sign-in
notice for 9 minutes, and a snapshot could not tell which step it was in.

- **Default (non-interactive): stream every step.** Add `--output-format
  stream-json --verbose`; in `-p` mode `stream-json` refuses to run without
  `--verbose` ("When using --print, --output-format=stream-json requires
  --verbose", checked 2026-12-05). Each line is one JSON event (`system`,
  `assistant` with `text` or `tool_use`, `user` with the `tool_result`,
  `result` at the end). Keep the raw stream and show a readable line per step
  on the pane:

  ```sh
  F='if .type=="assistant" then (.message.content[] | if .type=="tool_use" then "TOOL \(.name) \(.input|tostring|.[0:160])" elif .type=="text" then "TEXT \(.text|.[0:200])" else empty end) elif .type=="result" then "RESULT \(.subtype) turns=\(.num_turns)" else empty end'
  claude -p "$(cat <brief>)" --model <model> --output-format stream-json --verbose --permission-mode acceptEdits --allowedTools '<tools>' < /dev/null 2>&1 \
    | tee <log>.jsonl | jq -rc --unbuffered "$F"; echo DONE_$((50+1)) rc=${pipestatus[1]}
  ```

  The pane then shows `TOOL Bash {"command":"pnpm exec vitest …"}`-style
  lines, so `pane-snapshot` tells which command is running. The final report
  is the `result` field of the last line of `<log>.jsonl`
  (`tail -1 <log>.jsonl | jq -r .result`). `--unbuffered` matters: without it
  jq holds lines back and the pane looks stalled.
- **When you expect to speak to it midway: run it interactively.** Start
  `rmux claude` (Claude Code with the RMUX tmux shim; it takes the normal
  `claude` options) in the pane instead of `claude -p`. Its screen is the
  ordinary interface, so a snapshot reads directly, and `send-keys` adds an
  instruction. Completion is then not a process exit: ask it in the brief to
  write a result file, and wait on that. Not yet exercised for a dispatched
  task; record what happens the first time.
- **Put the prompt before `--allowedTools`.** That option takes several
  values and swallowed a prompt placed after it; Claude Code then stopped with
  "was read as a value of --allowedTools".
- **A fix round keeps the context** with `claude -p --continue "<fix brief>"`
  run from the same working directory (it resumes the latest conversation
  there; used for the T9b review fixes).

### Claude Code inside RMUX

Not exercised here; this is what the skill bundled with rmux
(`rmux claude install-skill`) states. `rmux claude [args]` starts Claude Code
with `--teammate-mode tmux` and gives that process a private `tmux` shim, so
its teammates run in RMUX panes. The orchestrating session keeps its normal
messaging with them, and both it and the user can look into or take over a
teammate's pane. Prefer it as the way to start a session that is going to
orchestrate. Verify the behaviour the first time it is used and update this
note.

## Agent Orchestration

- Maintain independent, clearly named sessions for concurrent agents and long-running tasks.
- Reuse existing sessions when continued interaction or context preservation is beneficial.
- Support asynchronous execution, progress monitoring, task delegation, follow-up instructions, and human intervention.
- Use isolated working directories or Git worktrees when concurrent agents may modify code.
- Verify task completion through explicit completion signals, exit codes, structured results, or generated artifacts. Do not treat terminal silence alone as successful completion.

## Session Management

- Keep agent-managed RMUX sessions separate from my existing tmux sessions and panes.
- Do not modify, terminate, or interfere with human-managed terminal sessions without explicit permission.
- Implement appropriate timeouts, error handling, output filtering, and process cleanup.
- Avoid aggressive polling, excessive terminal snapshots, and unnecessary session creation.
- Preserve sessions when further interaction is expected; clean up completed or abandoned sessions when appropriate.
- Never expose terminal sessions or credentials through public endpoints without explicit authorization. A `web-share` operator link can type into the session and is a credential. Share with `--spectator-only`, keep the pairing PIN on, and use no `--tunnel-provider` (a public tunnel) unless the user asks for one.

Before using an unfamiliar command or SDK capability, check `rmux <command> --help` on the installed version first, then the installed RMUX skill and the official documentation at https://rmux.io/docs/. The documentation describes the current release, which may not be the installed one.

Treat RMUX as a first-class, cross-platform terminal automation tool. Proactively leverage it when appropriate, regardless of which coding agent is currently acting as the orchestrator.

Respect the host agent's sandbox, permission, and approval boundaries. Never use persistent RMUX sessions to circumvent execution restrictions.
