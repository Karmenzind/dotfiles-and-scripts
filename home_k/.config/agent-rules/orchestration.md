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
- do not replace Codex with Claude, Cursor with Codex, or any other Executor without an explicit execution-metadata revision;
- if the selected Executor cannot be invoked, stop and report the constraint;
- Executor completion does not imply task acceptance;
- review and verification remain the Orchestrator's responsibility.

## Model selection

- Use the **non-fast** variant of a model. `-fast` serving variants are **more
  expensive**; the only permitted exception is the user explicitly asking for
  one. Do not choose a fast variant merely because it appears first in a list.
  (Corrected 2026-08-29: an earlier draft claimed a second exception for
  "inconsequential tasks" — the user never authorized it.)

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
  these need explicit approval and must be recorded before dispatch;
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
  it is waiting on input, authentication, permissions, or quota. Report how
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
