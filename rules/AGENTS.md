# pstack for Antigravity

The `pstack` plugin is active in this environment.

- **Entry point:** Use `/poteto-mode` for rigorous playbook-driven engineering, or invoke any specialized skill directly (`/how`, `/why`, `/architect`, `/arena`, `/pstack-swarm`, `/interrogate`, `/no-comments`, `/no-prose`, `/tdd`, `/reflect`, `/setup-pstack`, `/poteto-help`, `/codex-worker`).
- **Model configuration:** Run `/setup-pstack` once to configure both `~/.codex-worker/config.json` (Codex/Magpie workers) and `~/.agents/pstack-models.md` (Antigravity native subagent fallback tiers: `inherit`, `pro`, `flash`, `flash_lite`). To switch provider priority later, change `active_profile` in `~/.codex-worker/config.json` (e.g., `free-first` vs `stable-first`), or pass `--profile <name>` on a single urgent `run-codex.sh` dispatch.
- **Swarm naming:** To avoid colliding with Antigravity's built-in `/swarm` message-board tool, pstack's fan-out skill is named `/pstack-swarm`.
- **Context discipline:** Skills and `principle-*` leaves are loaded on demand via `read_file`. Do not preload them unnecessarily.

## pstack × codex-worker Routing (All-in Codex Worker)

Whenever `/poteto-mode` or any pstack skill dispatches a subagent, **default unconditionally to the bundled `codex-worker` skill** (`skills/codex-worker/SKILL.md` + `scripts/run-codex.sh` / `run-codex.ps1`) instead of `invoke_subagent`. Fall back to native `invoke_subagent` (`~/.agents/pstack-models.md`) **only** when:
1. The user explicitly asks for native subagents ("不用 codex" / "用原生"), OR
2. `run-codex.sh` fails with exit code `127` (`codex` binary not found), OR
3. The task requires Antigravity-exclusive capabilities listed in "Keep on Antigravity" below.

### Default Route: `codex-worker`

Keep the Antigravity main agent (Neon) as Architect, Spec Writer, Translator, and Code Reviewer, and delegate all execution to `codex-worker`:

- **Code writing, UI implementation, tests & E2E (`--sandbox workspace-write`)**:
  - **Complex backend / architecture / hard root-cause bugfix / multi-file refactoring / `perf-issue` / `hillclimb`**: `--tier complex`
  - **Frontend admin pages & UI**: `--tier complex --reasoning-effort medium` (reuses `complex` provider/fallback chain at `medium` reasoning effort)
  - **Standard features, scoped refactoring, frontend pure-logic layer (API/store/types), routine bugfix**: `--tier medium`
  - **Browser E2E tests** (via `wsl-ego-browser`, only when needed; skip E2E by default for backend-only or simple static UI tweaks unless explicitly requested): `--tier medium` (or `--tier simple` for narrow checks)
  - **Simple single-file edits, mechanical renames, unit tests, `comment-sicko` (`/no-comments`)**: `--tier simple`
- **Deep read-only codebase research (`--sandbox read-only`)**:
  - `/how`, `investigation`, `blast-radius`, large log/trace analysis: `--tier simple` (or `--tier medium` for deep multi-module audits).
  - **Translation rule**: Have Codex write structured facts, file paths, and call chains to `summary.md`. The Antigravity main agent MUST rewrite those findings into clear, natural prose for the user (overriding `/how`'s "do not substantially rewrite" rule).

### Keep on Antigravity (Main Agent or Native `invoke_subagent`)

- **Orchestration & communication**: Requirement clarification, architecture design, spec authoring, independent `git diff` review, and prose/editorial judgment (`judgment and prose`).
- **Antigravity-exclusive capabilities**: Tasks requiring Antigravity MCP tools or reading Antigravity session transcripts (`/recall`, `worktree-cleanup`).
- **Explicit user override**: High-craft visual pages or tasks where the user explicitly asks the main agent (Neon) to write directly or use native `invoke_subagent`.

### Precedence & Guardrails

- **Git ownership (overrides pstack worker/feature commit rules)**: Never let Codex run `git commit`, `git push`, `git reset --hard`, or open PRs. All Codex edits stay in the working tree; the Antigravity main agent owns `git diff` review, independent verification, `git commit`, and PR creation.
- **Spec hygiene & doc rule**: Never inline full `pstack` skill or principle docs into `.codex-tasks/<task-id>-spec.md`. Write concise specs with exact goal, interfaces, file boundaries, forbidden edits, and verification commands. Ephemeral files inside `.codex-tasks/` (auto-ignored via `.git/info/exclude`) are runtime handoff files, not project documentation.
- **Sequential writes in one workspace**: Run `codex-worker` write tasks sequentially in the main workspace unless separate `git worktree` paths are explicitly created per worker.
