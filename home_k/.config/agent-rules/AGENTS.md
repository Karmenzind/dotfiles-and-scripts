# Personal Agent Rules

These rules apply to AI coding agents running in my personal development environment.

They are independent of any specific company, repository, or project.

## Scope

This rule set defines:

- executor discovery and availability;
- model and reasoning selection metadata;
- cross-agent delegation behavior;
- runtime/tool capabilities;
- browser verification defaults;
- personal orchestration conventions;
- planning-phase behavior;
- git commit and push conventions;
- development tool resolution;
- configuration change scoping.

Project and repository rules always remain authoritative for project-specific behavior.

## General principles

- Never silently substitute an unavailable Executor or Model.
- Treat Executor, Model, Reasoning, and Execution Mode as independent dimensions.
- Prefer explicit delegation over simulating another Executor with an internal subagent.
- Use current executor capability metadata rather than assumptions when planning delegation.
- Report conflicts between these rules and repository-local rules instead of silently resolving them.

## Content boundary: no work-project content

These rules live in a public personal dotfiles repository. Never write the
actual content of an employer's business or work projects into them, or into
any other file in that repository (agent entry points, docs, commit messages).
This covers, for example:

- company, client, product, project, and repository names;
- business concepts, workflows, and domain terms;
- versions, identifiers, environment variable names, hostnames, paths, and
  data taken from work code or systems.

Rules about *how to treat* work projects are welcome: how to approach an
unfamiliar company codebase, when to ask before acting, where project-local
rules take precedence, and similar process guidance. When a rule comes from an
incident in a work project, keep only the behavior: describe what the agent
did and what it should have done, with generic placeholders ("a work
repository", "a version the user named", "a feature flag"), and leave out what
the project is or does. Facts that only make sense for one work project belong
in that project's own repository or in machine-local files outside this
repository.

## Language

Write these rules in English, including any rule extracted here from an
agent-specific file.

See:

- `communication.md` — language and style for user-facing output and messages sent through the user's account
- `executors.md` — enumerating executors and their models
- `orchestration.md` — self-directed orchestration without a plan set, delegation, model selection, pre-dispatch checks
- `runtime.md` — running services and discovered runtime state
- `rmux.md` — when long executor tasks and commands must run in an RMUX session, and how to wait on and read one
- `browser.md` — browser verification capability
- `planning.md` — planning-phase behavior and what counts as verified
- `git.md` — commit messages, commit scope, pushing, branching
- `tooling.md` — tool resolution, Node.js (fnm + pnpm) and Python conventions, database clients
- `config-scope.md` — scoping configuration changes and their guards
