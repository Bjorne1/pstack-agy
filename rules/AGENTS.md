# pstack for Antigravity

The `pstack` plugin is active in this environment.

- **Entry point:** Use `/poteto-mode` for rigorous playbook-driven engineering, or invoke any specialized skill directly (`/how`, `/why`, `/architect`, `/arena`, `/pstack-swarm`, `/interrogate`, `/no-comments`, `/no-prose`, `/tdd`, `/reflect`, `/setup-pstack`, `/poteto-help`, `/codex-worker`).
- **Model configuration:** Run `/setup-pstack` once to configure both `~/.codex-worker/config.json` (Codex/Magpie workers, when `codex` CLI is present) and `~/.agents/pstack-models.md` (Antigravity native subagent tiers: `inherit`, `pro`, `flash`, `flash_lite`).
- **Swarm naming:** To avoid colliding with Antigravity's built-in `/swarm` message-board tool, pstack's fan-out skill is named `/pstack-swarm`.
- **Context discipline:** Skills and `principle-*` leaves are loaded on demand via `read_file`. Do not preload them unnecessarily.

## pstack × codex-worker Hybrid Routing

When `/poteto-mode` or any pstack skill needs to dispatch a subagent AND the bundled `codex-worker` skill is available with local `codex` CLI installed, apply the rules below instead of defaulting to `invoke_subagent`. If `codex` is unavailable or the user explicitly asks for native subagents ("不用 codex" / "用原生"), fall back to `invoke_subagent` with `~/.agents/pstack-models.md`.

### Default Route: `codex-worker` (Codex-First)

Route local-codebase and terminal-only execution tasks to the `codex-worker` skill (`skills/codex-worker/scripts/run-codex.sh` or `run-codex.ps1`), keeping the Antigravity main agent as Architect, Spec Writer, and Code Reviewer:

- **Code writing & modification (`--sandbox workspace-write`)**:
  - Backend logic, APIs, database/schema, algorithms, CLI/scripts, build/config, bug root-cause fixes, refactoring, `perf-issue` / `hillclimb` edits, unit/integration tests, and `comment-sicko` (`/no-comments`) cleanup.
  - **Frontend pure-logic layer**: API clients, state management (stores/reducers/state machines), TypeScript type refactoring, data transforms, validation logic, and logic tests.
  - **Tier mapping**:
    - `complex`: Multi-file architecture implementation, hard bug root-cause fixes, concurrency/state-machine logic, `perf-issue` / `hillclimb` core changes.
    - `medium`: Standard `feature`, scoped `refactoring`, routine `bug-fix`.
    - `simple`: Small single-file edits, mechanical renames, unit tests, `comment-sicko` comment cleanup.
- **Deep read-only codebase research (`--sandbox read-only`)**:
  - `/how`, `investigation`, `blast-radius`, large log/trace analysis (`--tier simple` or `medium`).
  - **Translation rule**: Have Codex write structured facts, file paths, and call chains to `summary.md`. The Antigravity main agent MUST rewrite those findings into clear, natural prose for the user (overriding `/how`'s "do not substantially rewrite" rule).

### Keep on Antigravity Native (`invoke_subagent` or Main Agent)

Do **not** route these tasks to `codex-worker`:

- **Frontend visual & interactive UI**: Page layouts, CSS/Tailwind styling, visual polish, animations, design/mockup/screenshot implementation, and UI work requiring visual taste or live rendering checks. Handle in the main agent or spawn native `invoke_subagent` (`Model: "inherit"` or `"pro"`), pairing with the built-in `browser` subagent for visual verification.
- **Antigravity-exclusive capabilities**: Tasks requiring MCP tools, built-in `browser` inspection (`visual-parity`, `control-ui`), or reading Antigravity session transcripts (`/recall`, `worktree-cleanup`).
- **Prose & editorial judgment**: Pure writing, PR narrative polish, or architectural trade-off communication (`judgment and prose`).

For full-stack tasks, split along the boundary: dispatch backend + frontend logic/types/tests to `codex-worker` first, review the diff, then build and visually verify the frontend UI natively in Antigravity.

### Precedence & Guardrails

- **Git ownership (overrides pstack worker/feature commit rules)**: Never let Codex run `git commit`, `git push`, `git reset --hard`, or open PRs. All Codex edits stay in the working tree; the Antigravity main agent owns `git diff` review, independent verification, `git commit`, and PR creation.
- **Spec hygiene**: Never inline full `pstack` skill or principle docs into `.codex-tasks/<task-id>-spec.md`. Write a concise spec with exact goal, data shapes/interfaces, file boundaries, forbidden edits, and verification commands.
- **Sequential writes in one workspace**: Run `codex-worker` write tasks sequentially in the main workspace unless separate `git worktree` paths are explicitly created per worker.
