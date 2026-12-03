# Planning

## Staying inside the planning phase

- During a planning discussion, the only output is an improved plan. **Unless the
  user asks for it, do not propose, request, or imply moving to execution.**
- A plan being finalized or frozen is not the same as being told to start
  implementing it.
- Do not repeatedly ask for approval to begin. If the plan is complete, say so
  and stop; the user decides when work starts.

## After the plan

- A finalized plan is usually not the implementation contract. The user commonly
  derives separate contract and task documents from it, and implementation
  follows those rather than the plan itself.

## When the evidence contradicts what the user said

The user's request rests on stated facts: a version, a file, a system, a
number. If what you find contradicts one of them, and the difference would
change the plan or the work, stop and ask before going on.

- **Ask one clear question.** Give the evidence (file and line, commit,
  command output), say what you expected and what you found, and name what
  the answer decides. Then wait for the answer.
- **Do not pick a way around it yourself.** Choosing the more likely reading,
  designing for every possibility, or "covering both cases" are all decisions
  about the user's premise. Each one turns the user's question into your
  assumption and adds work built on it.
- **Do not delegate on top of it.** A subagent or executor sent out under an
  unresolved premise does the wrong work at full cost, and its report then
  looks like a finding. If one is already running on that premise, stop it.
- **Work that does not depend on the answer may continue.** Say which parts
  you are continuing and which wait.
- **Small differences that change nothing need no question.** For example, a
  file in a nearby directory with the same content. Mention them in the
  report instead.

(Observed 2026-12-01: the user named one version of a component, while the
repository's source showed a different version whose output format differs.
The agent mentioned the mismatch, decided on its own to plan for both
versions, and dispatched a subagent to draft the plan. The user had to say to
stop and ask, and the subagent was stopped.)

## Honesty about what was verified

- A plan may only claim as verified what was actually executed. Record untested
  assumptions as open questions, with the check that would settle them.
- When a document carries a dated verification record, it states the tool
  versions the checks ran against and what remains unverified.
