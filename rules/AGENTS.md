# pstack for Antigravity

The `pstack` plugin is active in this environment.

- **Entry point:** Use `/poteto-mode` for rigorous playbook-driven engineering, or invoke any specialized skill directly (`/how`, `/why`, `/architect`, `/arena`, `/pstack-swarm`, `/interrogate`, `/no-comments`, `/no-prose`, `/tdd`, `/reflect`, `/setup-pstack`, `/poteto-help`, `/codex-worker`).
- **Model & backend configuration:** Read `<workspace>/.agents/pstack-models.md` (project override) if present, otherwise `~/.agents/pstack-models.md`. Run `/setup-pstack` to configure both the subagent execution backend (`subagent_backend`) and per-role models (`~/.agents/pstack-models.md` for Antigravity native tiers `inherit`, `pro`, `flash`, `flash_lite`; `~/.codex-worker/config.json` when using `codex-worker`).
- **Swarm naming:** To avoid colliding with Antigravity's built-in `/swarm` message-board tool, pstack's fan-out skill is named `/pstack-swarm`.
- **Context discipline:** Skills and `principle-*` leaves are loaded on demand via `read_file`. Do not preload them unnecessarily.

## Subagent Backend Routing (Configurable)

Before `/poteto-mode` or any pstack skill dispatches a subagent, resolve `subagent_backend` in this order:

1. **Per-turn user override:** If the user explicitly asks for native subagents ("不用 codex" / "用原生" / "用主模型") → `native`; if they explicitly ask for Codex ("用 codex" / "派给 codex-worker") → `codex-worker`.
2. **Settings file (`# subagent_backend:` line):** Check `<workspace>/.agents/pstack-models.md` first, then `~/.agents/pstack-models.md`:
   - `# subagent_backend: native` → **`native`**
   - `# subagent_backend: codex-worker` → **`codex-worker`**
3. **Default when `# subagent_backend:` is absent:** Use `codex-worker` if `~/.codex-worker/config.json` (or `<workspace>/.codex-tasks/config.json`) exists; otherwise `native`.

### Route A: `native` (Antigravity Native `invoke_subagent`)

- Dispatch subagents directly via Antigravity's native `invoke_subagent` tool (`TypeName: "poteto-agent"`, `"self"`, or `"research"`). Do **not** load or invoke `codex-worker`.
- Resolve each role's `Model` tier from `pstack-models.md` (`inherit`, `pro`, `flash`, or `flash_lite`). Use `inherit` (or `inherit-parent` / `auto`, which omits `Model` or passes `"inherit"`) to run subagents on Antigravity's current main model.
- Use `Workspace: "share"` (or `"branch"`) for write workers and `"inherit"` for read-only reviewers.

### Route B: `codex-worker` (Codex CLI + Magpie)

- Load `skills/codex-worker/SKILL.md` on demand and follow its **pstack Subagent Tier Mapping & Guardrails** section (`scripts/run-codex.sh` / `run-codex.ps1`).
- Keep the Antigravity main agent as Architect, Spec Writer, Translator, and Code Reviewer; never let Codex run `git commit`, `git push`, `git reset --hard`, or open PRs.
- Fall back to native `invoke_subagent` when `run-codex.sh` fails with exit code `127` (`codex` binary not found), or when the task requires Antigravity-exclusive capabilities (MCP tools, Antigravity session transcripts `/recall`, `worktree-cleanup`, or high-craft visual pages requested directly on the main agent).

## Subagent Delegation Discipline (Main Agent)

Apply these guardrails whenever delegating implementation or review work (whether via `/poteto-mode` or direct user request, especially when dispatching to faster execution models such as `Gemini Helium (High)`):

- **Pre-map blast radius before dispatch:** Use CodeGraph / `rg` to trace all peripheral touchpoints before writing the brief — framework wiring (e.g. `@MapperScan`, bean names), shared utilities used by legacy paths, DB/DTO field limits, scheduled/sync jobs, and sibling entry points — and list every target file explicitly rather than expecting the worker to discover them.
- **Slice large changes by seam:** Do not bundle a new core engine and all peripheral caller/adapter changes into a single oversized subagent task. Split into focused units (core logic + unit tests vs. peripheral callers/persistence/jobs) to keep worker context sharp.
- **Spell out non-obvious invariants:** Verify existing helper semantics before delegating and state tricky edge cases explicitly in the brief (e.g. downward score/boundary rules, negative/null guards, version/tenant isolation, transaction boundaries).
- **Reuse reviewer sessions on follow-up audits:** When using `codex-worker` (`--sandbox read-only`) for round 2+ re-audits of the same task, pass `--resume-last` (`-ResumeLast`) by default to reuse the warmed prompt cache; only start a fresh session when the user requests a blind audit or the resumed run fails.
