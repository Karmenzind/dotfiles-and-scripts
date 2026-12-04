# RMUX — Programmable Terminal Management

RMUX is available as a programmable terminal multiplexer for agent-driven terminal automation. Proactively leverage its capabilities when they improve execution reliability, observability, concurrency, or context efficiency.

## Usage Guidelines

- Prefer RMUX for interactive CLI tools, persistent terminal sessions, long-running processes, development servers, and multi-agent orchestration.
- Use RMUX to launch, monitor, interact with, and resume independent agent sessions, including Claude Code, Codex, Cursor, and other coding agents.
- Leverage structured terminal snapshots, text locators, event subscriptions, and condition-based waiting instead of repeatedly polling and parsing raw terminal output.
- Encapsulate repetitive terminal interactions in deterministic scripts using the RMUX SDK where appropriate, minimizing unnecessary LLM tool calls and context consumption.
- Prefer native headless interfaces, structured output, and ordinary shell execution for simple or non-interactive tasks. Do not introduce RMUX where it provides no meaningful benefit.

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
- Never expose terminal sessions or credentials through public endpoints without explicit authorization.

Consult the installed RMUX skill, if available, or refer to the official documentation at https://rmux.io/docs/ before using unfamiliar commands or SDK capabilities.

Treat RMUX as a first-class, cross-platform terminal automation tool. Proactively leverage it when appropriate, regardless of which coding agent is currently acting as the orchestrator.

Respect the host agent's sandbox, permission, and approval boundaries. Never use persistent RMUX sessions to circumvent execution restrictions.
