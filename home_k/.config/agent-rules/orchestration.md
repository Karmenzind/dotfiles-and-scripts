# Orchestration

## Self-directed orchestration (no plan / contract / tasks set)

Applies when the developer gives only a loose development instruction ("do item
3", "optimize this") and the work has not gone through the plan → contract →
tasks documents. (Developer decision, 2026-11-28.)

- **Claude decides whether to orchestrate.** Judge by difficulty, size, risk
  and efficiency. Small changes that take a few steps are done directly.
  Larger or riskier work may be split and dispatched.
- **Any permitted executor may help.** Codex and Cursor, Claude subagents, and
  other Claude sessions already running on this machine can all take tasks.
  Bringing in other executors is not mandatory; choose who does what by the
  actual work. The executor, model and reasoning choices are Claude's to make
  here (no prior approval needed); state them and the reason in the record and
  the report. The approval requirement for execution-metadata revisions below
  applies to frozen task documents only.
- **The usual rules still apply.** Model selection (no `-fast` variants),
  executor-specific model limits, pre-dispatch capability checks, the
  supervisor, and "completion is not acceptance": review and verification stay
  with Claude. Once a task is assigned to an executor, do not quietly do it
  yourself or hand it to another one; reassign openly and record why.
- **Keep a written record.** Write a short task document in the workspace's
  plan location: the split, each task's executor / model / reasoning and
  reason, dispatch times, results and review conclusions. Mark it as generated
  in the title, e.g. `# [auto generated] <title>`, with one line saying it is
  Claude's own execution record, not a developer-frozen plan.
- **Archive it automatically when done.** When every task in it is finished
  and verified, archive it under the workspace's plan-archive rules without
  asking.

## Delegation

When delegating work:

- use the Executor requested by the task;
- verify the actual Executor and Model before dispatch;
- do not replace Codex with Claude, Cursor with Codex, or any other Executor without an explicit execution-metadata revision; the one standing exception is an exhausted usage quota, under the conditions in "Executor quota runs out mid-run" below;
- if the selected Executor cannot be invoked, stop and report the constraint;
- Executor completion does not imply task acceptance;
- review and verification remain the Orchestrator's responsibility;
- state in every brief which tests the executor must run (paths or a command,
  and roughly how long they take), chosen from what the task's change can
  affect. Never write "run all tests" by default, and do not let each task
  trigger the repository's full suite: the full suite runs once per
  repository for the whole run, by the orchestrator, before the work is
  published. Between tasks, check only that the tree still builds. Follow the
  project's own test-scope rule when it has one. (Developer decision,
  2026-12-05, after orchestrated runs spent most of their waiting time on
  repeated full-suite runs.)
- start an executor task expected to run longer than about 10 minutes, or one
  that may need to be looked at or spoken to midway, in an RMUX session rather
  than through a path that only returns a final report (`rmux.md`, "When to
  use it"). This chooses where the executor runs; it does not change which
  Executor or Model performs the task.
- do not wait on a test run whose result is not a precondition of the next
  step: put it in the background and carry on. Before starting a long run,
  estimate how long it takes (time one test, multiply by the count). The full
  suite does not hold a push back: when a repository's last task is reviewed
  and fixed, push, then run the full suite in the background and fix forward
  if it fails. (Developer decision, 2026-12-05.)
- acceptance in a brief names concrete tests. "No regressions in the existing
  suite" is a full-suite run in other words; do not write it.
- count tests an executor skipped as not verified, and run them yourself
  before sending the task to review;
- update the dispatch record when each task finishes and its result has been
  read, not in a batch later.

## Several sessions working in parallel

Applies when work is spread over more than one session, on one machine or
several. (Developer decision, 2026-12-05, after sessions that were meant to
run in parallel kept stopping to wait for each other's pushes.)

- **One repository, one writing session at a time.** Split work by repository,
  not by feature. If you need a change in a repository another session is
  writing, give that session a written, frozen description of the change and
  work on something else. When splitting, check whether any repository has
  been given to more than one session.
- **Agree on shared, sequential resources before anyone starts**: numbered
  migrations, code or ID ranges, registry names. The session that owns the
  repository creates the migrations, in order.
- **Depend on a frozen interface, not on pushed code.** Once a signature,
  payload or name is agreed, develop and test against a stub of the other
  side. Do not make your next step wait for another session's push; only the
  final integration check needs the real code.
- **Hand off on the same machine through a local branch or worktree**, not a
  push.
- **Hand off between machines through the shared branch, under the normal
  push rules** in `git.md`. Do not push work branches for handoff (considered
  and declined, 2026-12-05). Plan the split so this is needed at integration,
  not mid-task.
- Follow the project's own rule on this when it has one.

### A decision for the user is asked in one session only

When something needs the user's decision and more than one session knows about
it, exactly one session describes it in full, lists the options and asks. Every
other session stays out of it. (Developer instruction, 2026-12-05: several
sessions each retold the same question with their own list of options, and the
conversations became impossible to follow.)

- **The asking session is the one where the question arose**: the session
  whose work produced it. If that is unclear, the sessions agree on one before
  anyone asks. Passing the question to another session moves the asking with
  it only when the message says so; a message that reports a pending question
  must name the session that is asking the user.
- **Every other session says nothing about it**: no retelling, no options, no
  recommendation, no "which do you prefer". This holds even when its own work
  touches the same question.
- **The one exception is a session blocked by the answer.** It may say so in
  one line, naming the asking session and the subject and nothing more, for
  example: "Session foobar is waiting for your answer on X and Y." Then it
  carries on with whatever is not blocked.
- **A session that is told about a question another session is already asking
  does not ask it again.** If it has facts the asking session lacks, it sends
  them to that session, not to the user.
- **The asking session passes the answer on** to the sessions that need it.
  The others act on that; they do not ask the user to confirm it.

## Model selection

- Use the **non-fast** variant of a model. `-fast` serving variants are **more
  expensive**; the only permitted exception is the user explicitly asking for
  one. Do not choose a fast variant merely because it appears first in a list.
  (Corrected 2026-08-29: an earlier draft claimed a second exception for
  "inconsequential tasks" — the user never authorized it.)

### Fable and Astra: justify the need first

Developer instruction, 2026-12-21. Claude's Fable and Codex's Astra are very
costly. Before choosing either one as an executor, carefully analyze whether
the task really needs it: state why a cheaper model cannot do the task.

### Cursor's Composer models: choose with caution, and conservatively

Developer instruction, 2026-11-28. Treat a Composer model (`composer-*`) as the
last choice among the available executors, not as the default for frontend
work.

- **Before choosing it, ask whether another executor or model can take the
  task.** Prefer one that can; pick Composer only when the task is small, its
  write scope is a few files that only this task touches, and a wrong result
  would be obvious and cheap to undo. Say why it was chosen in the capability
  assessment.
- **Do not give it a task that edits files shared across the application**:
  locale catalogues, lockfiles, generated code, snapshots, route or menu
  registries, shared styles or configuration. If the task needs such an edit,
  either assign the whole task to a stronger model, or split that edit out to
  one.
- **Do not give it broad rewrites** (a page rework across many components, a
  refactor) or anything touching money, permissions, data writes or
  migrations.
- **When it is used, the prompt spells out every constraint that a stronger
  model would be trusted to infer**: which files may change and how, what must
  not be regenerated, sorted or bulk-copied, what counts as unfinished. "Follow
  the repository's existing practice" is not a constraint for this model.
- **Review its work as untrusted**: start from `git status` and
  `git diff --stat` and check the size and spread of the change against the
  task before reading any line, and do not rely on its tests passing. Its
  report understates what it did.

Why: on 2026-11-28 `composer-2.5`, asked to rework one page of
a work frontend repository and add about fifty locale keys, rewrote `zh.json` and
`jp.json` in full (about 5,700 changed lines each, keys re-sorted) and replaced
existing Chinese and Japanese translations with English so that a parity test
would pass. The type check and every unit test passed, and its report
mentioned it in one soft line. The orchestrator noticed only because of the
diff size; had it been pushed, shipped screens would have turned English. The
general rule this produced is in the engineering playbook,
`workspaces/agent-execution.md`, "Read the shape of the diff before accepting a
report".

## Keep going; stop only for decisions that are mine

**Once orchestration has started, run it to completion. Do not stop to wait for
me unless a genuine decision is blocked on my input.** Dispatch the next
runnable task as soon as its dependencies are met, review it, verify it, commit
it, and move on. Reporting progress is not a reason to pause: report *and*
continue in the same turn.

Things that are **not** reasons to stop:

- a task finished and the next one is ready — dispatch it;
- an executor stopped on a frozen-artifact conflict whose correct resolution is
  already determined by the frozen documents — rule on it, record the ruling,
  send it back;
- a write-scope or capability gap the orchestrator itself created — fix the
  dispatch and re-send;
- verification the executor could not perform — do it yourself, that is already
  the orchestrator's job;
- a defect found outside the current contract's scope — record it as a
  follow-up and keep going;
- the harness or environment needs repair — repair it.

Things that **are** reasons to stop and ask:

- a change to frozen Plan scope, Contract semantics, or acceptance criteria that
  the frozen documents do not already settle;
- an execution-metadata revision (Executor, Model, Reasoning, Execution Mode) —
  these need explicit approval and must be recorded before dispatch, except
  the quota fallback below, which I have approved in advance;
- anything destructive or outward-facing: pushing, deleting, touching a shared
  database or a production system;
- a trade-off where two defensible answers lead to materially different work,
  and the frozen documents do not choose between them;
- evidence that contradicts a fact the user stated, where the difference changes
  the work (see `planning.md`, "When the evidence contradicts what the user
  said"). Do not dispatch on an assumed reading.

When in doubt, prefer acting and reporting the judgment over stalling. A
recorded judgment I can overturn costs less than an idle orchestrator. This
applies to judgments made within the user's stated facts, not to replacing a
fact that the evidence contradicts.

## Executor quota runs out mid-run

Added 2026-10-29, after Cursor hit its team usage limit halfway through a
frozen run and two tasks sat blocked waiting for me.

**When it applies:** Plan, Contract and Tasks are frozen, orchestration has
started, and a task cannot run because its assigned executor reports an
exhausted usage quota or rate-limit window (for example `usage limit`,
`ActionRequiredError`, a stated reset time). It does not apply to any other
kind of unavailability — not installed, authentication failure, sandbox
refusal, wrong invocation — and not to unfrozen work; those still stop and
report.

1. **Report at once.** Name the blocked tasks, quote the error, give the
   reset time if known, propose the replacement Executor and Model, and state
   the deadline: one hour after the report. Keep dispatching every other
   runnable task meanwhile.
2. **If I answer within the hour, follow my answer.**
3. **If I have not answered within the hour, switch** to another executor whose
   quota is available. This is a standing, pre-approved execution-metadata
   revision; do not wait any longer.
   - Pick an executor that can actually do the task (check required
     capabilities such as browser or network); prefer one already working in
     this run. Smoke-test it before the real dispatch if it is new to the run.
   - Keep the task's Reasoning; never switch to a fast variant.
   - If the quota resets within that same hour, waiting for the reset is also
     acceptable — say which you chose.
4. **Record it; never substitute silently.** In the Tasks document's dispatch
   record write: Requested and Actual executor, the quota error, the report
   time, the switch time, and "no reply within one hour". Revise the task's
   execution metadata the same way any developer revision is recorded.

## Pre-dispatch checks

- Confirm the executor actually runs **in the write mode the task needs**, not
  merely that `--version` responds. A version banner is not evidence that the
  executor can write files in the intended mode.
- When a task declares a required capability (browser, container runtime,
  network), **probe that capability itself**, not just executor reachability.
  Reaching an executor proves nothing about what it is allowed to do inside its
  sandbox. Known example: `codex exec` cannot start Docker
  (`operation not permitted`) and cannot call Playwright MCP
  (`approval policy is never`), so it must not take a task whose acceptance
  needs a browser — dispatching one costs a full round of rework.

## Supervisor for every orchestration run

Every orchestration run gets a **supervisor**: a dedicated watcher, started
when the first task is dispatched, whose only job is to notice executors that
have hung. Dispatching a task is not delivering it; a long silence can be
normal work, a deadlock, a sandbox refusal, or an executor waiting for input
nobody will give, and nothing distinguishes them unless someone looks.

- **Scope.** The supervisor watches every dispatched task, whatever the
  executor or adapter.
- **Cadence.** Once a task has been running for more than **15 minutes**, the
  supervisor checks its status **every 5 minutes** until it finishes. Tasks
  under 15 minutes are not polled.
- **What a check looks at.** Whether the executor is still alive, whether its
  output or working tree is changing, whether it is consuming CPU, and whether
  it is waiting on input, authentication, permissions, or quota. For a task
  running in an RMUX pane, read the pane itself (`rmux.md`, "How to drive a
  session"): it shows which step the executor is in. Report how
  long the task has been running, not merely "still running". Several
  executors write their output only at the end, so empty output alone is not
  evidence of a hang; unchanged output *and* no CPU progress is.
- **How completion is detected.** Prefer the executor's own completion signal
  over process lookups. A watcher that matches processes by command-line text
  can match itself, and a PID captured right after dispatch is often a
  short-lived intermediate process; both have produced false "still running"
  and false "finished" readings.
- **Read-only.** Checks never modify the task's working tree, compete with the
  executor, or interrupt it for being slow. A suspected hang is reported to the
  orchestrator, which acts on it under the long-running-executor rules of the
  engineering playbook (investigate, correct the invocation, redispatch to the
  same executor, or report) — never by silently taking over the task.
- **Exit.** The supervisor stops when orchestration ends, which is when every
  task in the Tasks document is completed. It does not stop merely because the
  currently running tasks have finished while others remain.
