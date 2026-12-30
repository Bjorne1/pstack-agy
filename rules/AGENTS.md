# pstack for Antigravity

The `pstack` plugin is active in this environment.

- **Entry point:** Use `/poteto-mode` for rigorous playbook-driven engineering, or invoke any specialized skill directly (`/how`, `/why`, `/architect`, `/arena`, `/pstack-swarm`, `/interrogate`, `/no-comments`, `/no-prose`, `/tdd`, `/reflect`, `/setup-pstack`, `/poteto-help`, `/codex-worker`).
- **Model configuration:** Read `<workspace>/.agents/pstack-models.md` (project override) if present, otherwise `~/.agents/pstack-models.md`. Run `/setup-pstack` to configure per-role native tiers (`inherit`, `pro`, `flash`, `flash_lite`) and optionally initialize `~/.codex-worker/config.json` for `codex-worker`.
- **Swarm naming:** To avoid colliding with Antigravity's built-in `/swarm` message-board tool, pstack's fan-out skill is named `/pstack-swarm`.
- **Context discipline:** Skills and `principle-*` leaves are loaded on demand via `read_file`. Do not preload them unnecessarily.

## Subagent Execution & `/poteto-mode` Audit Gate

### Default Execution (Antigravity Native)

- Dispatch subagents directly via Antigravity's native `invoke_subagent` tool (`TypeName: "poteto-agent"`, `"self"`, or `"research"`).
- Resolve each role's `Model` tier from `<workspace>/.agents/pstack-models.md` (if present) or `~/.agents/pstack-models.md` (`inherit`, `pro`, `flash`, or `flash_lite`). Use `inherit` (or `inherit-parent` / `auto`, which omits `Model` or passes `"inherit"`) to run subagents on Antigravity's current main model.
- Use `Workspace: "share"` (or `"branch"`) for write workers and `"inherit"` for read-only reviewers.
- **Explicit on-demand override:** When the user explicitly asks to delegate coding, research, or review to Codex ("用 codex" / "派给 codex-worker"), load `skills/codex-worker/SKILL.md` on demand and follow its guardrails.

### `/poteto-mode` Post-Change Audit Gate (`codex-worker`)

Inside `/poteto-mode` only, after implementation and local verification finish with substantive code, logic, or config changes (`git diff` non-empty):

- **Skip audit when:** the task is read-only (`/how`, `/why`, `investigation`, `blast-radius`), edits are purely docs/comments/trivial one-line typos (e.g. `/no-comments`), the user explicitly waives review ("跳过审核" / "不用审"), or local `codex` CLI is unavailable (exit code `127` — note briefly and continue).
- **Dispatch:** Load `skills/codex-worker/SKILL.md` on demand, write a concise audit spec using `skills/codex-worker/resources/audit-task.md` to `.codex-tasks/<task-id>-audit-spec.md`, and run `scripts/run-codex.sh` (or `run-codex.ps1`) with `--sandbox read-only`.
  - **Tier resolution:** Use `--tier review` when a `review` tier is defined in `~/.codex-worker/config.json` (or `<workspace>/.codex-tasks/config.json`); otherwise fall back to `--tier complex --reasoning-effort medium`.
- **Verdict & Rework Loop:** Judge each finding on its merits. For genuine `Blocker` issues, spawn a fresh native subagent to fix, re-verify locally, and re-audit with `--sandbox read-only --resume-last` (`-ResumeLast`) to reuse the warmed round-1 session cache. Cap automatic rework at **2 rounds**; if blockers remain after 2 rounds, halt and report the exact disagreement to the user. Reject false positives with brief rationale in the final report.

## Subagent Delegation Discipline (Main Agent)

Apply these guardrails whenever delegating implementation or review work (whether via `/poteto-mode` or direct user request, especially when dispatching to faster execution models such as `Gemini Helium (High)`):

- **Pre-map blast radius before dispatch:** Use CodeGraph / `rg` to trace all peripheral touchpoints before writing the brief — framework wiring (e.g. `@MapperScan`, bean names), shared utilities used by legacy paths, DB/DTO field limits, scheduled/sync jobs, and sibling entry points — and list every target file explicitly rather than expecting the worker to discover them.
- **Slice large changes by seam:** Do not bundle a new core engine and all peripheral caller/adapter changes into a single oversized subagent task. Split into focused units (core logic + unit tests vs. peripheral callers/persistence/jobs) to keep worker context sharp.
- **Spell out non-obvious invariants:** Verify existing helper semantics before delegating and state tricky edge cases explicitly in the brief (e.g. downward score/boundary rules, negative/null guards, version/tenant isolation, transaction boundaries).
- **Reuse reviewer sessions on follow-up audits:** When using `codex-worker` (`--sandbox read-only`) for round 2+ re-audits of the same task, pass `--resume-last` (`-ResumeLast`) by default to reuse the warmed prompt cache; start a fresh session for new tasks, when the user requests a blind audit, or when the resumed run fails.
