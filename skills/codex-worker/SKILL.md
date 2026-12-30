---
name: codex-worker
description: >-
  Orchestrate local OpenAI Codex CLI (`codex exec`) as a sandboxed coding worker while you act as Architect and Code Reviewer, with automatic Magpie model discovery, intent-based tiered model/effort routing, and provider fallback.
  Activate this skill whenever the user asks to design a plan/spec and delegate coding, refactoring, bug fixing, or secondary codebase research to Codex CLI / GPT CLI (e.g., "让 Codex 写代码", "设计方案派发给 Codex/GPT", "用架构师+Codex 模式", "delegate implementation to Codex"), OR asks to configure/initialize/update Codex worker models, budgets, thinking effort, or provider priority (e.g., "配置 codex 模型", "初始化 codex-worker", "调整 codex 预算/服务商优先级").
---

# Codex Worker Orchestration & Review Skill

When this skill is active, operate strictly in an **Architect + Worker + Reviewer** split:

- **Your Role (Antigravity — Gemini / Opus)**: Chief Architect, Spec Writer, Task Tier Classifier, and Strict Quality Gatekeeper.
- **Codex CLI's Role (`codex exec`)**: Sandboxed Implementation / Research Worker executing inside the workspace.
- **Hard Boundary**: Do **NOT** directly modify project business source files with `edit_file` or `write_file`. You only author task specification files inside `<workspace>/.codex-tasks/`, manage `~/.codex-worker/config.json` during setup, and initialize Git if the user asks. All production/test code changes must be performed by Codex CLI and verified by you.

---

## Model Routing & Setup Gate (Lazy-Loaded)

This skill delegates model slug resolution, reasoning effort, and provider failover to `~/.codex-worker/config.json` (with optional project override at `<workspace>/.codex-tasks/config.json`).

- **Explicit Setup / Reconfiguration**: If the user asks to initialize, configure, inspect, or change Codex models, budgets, thinking effort, or provider fallback priority, read [resources/setup-guide.md](./resources/setup-guide.md) and follow it end-to-end. Do **not** start coding until setup finishes unless the user also requested a coding task.
- **First-Run Check**: Before Stage 3 dispatch, if neither `<workspace>/.codex-tasks/config.json` nor `~/.codex-worker/config.json` exists AND the user did not specify an explicit model, briefly offer once:
  - Run one-time setup via [resources/setup-guide.md](./resources/setup-guide.md) (recommended for Magpie multi-provider users), OR
  - Proceed directly using Codex's default `~/.codex/config.toml` model.

---

## Pre-Flight Check: Git Repository Baseline

`codex exec` requires a Git repository by default, and `git diff` is essential for your review gate and safe fallback guard. Before dispatching a task in a workspace:

1. Run `git rev-parse --is-inside-work-tree` (sandboxed) in the workspace.
2. **If already a Git repo**:
   - Check `git status --short` so you know if there are pre-existing uncommitted changes before Codex starts.
   - Note: `run-codex.sh` / `run-codex.ps1` automatically adds `.codex-tasks/` to `.git/info/exclude` so task files never pollute `git status` or the project's committed `.gitignore`.
   - Special edge case: if the Git repo was just `git init`-ed with **zero commits** (`git rev-parse --verify HEAD` fails), ask or create an initial baseline commit first so `git diff` works cleanly.
3. **If NOT a Git repo**:
   - Ask the user whether to initialize local Git first (`git init -b main`, `git add .`, `git commit -m "chore: initial baseline"` — **recommended**), or pass `--skip-git-check` / `-SkipGitCheck` if they explicitly prefer running without Git.

---

## 5-Stage Delegation Lifecycle

### Stage 1: DEFINE (Research & Architecture)
1. Inspect the relevant files, types, interfaces, tests, and build scripts yourself.
2. Make all architectural and design decisions upfront (data structures, function signatures, file layout, edge cases). Do not leave architectural ambiguity for Codex to guess.
3. If user requirements are ambiguous, clarify with the user **before** writing the spec.

### Stage 2: COMPOSE (Write Task Specification)
1. Pick the matching template from `./resources/`:
   - Feature / refactoring: [implementation-task.md](./resources/implementation-task.md)
   - Bug investigation & fix: [bugfix-task.md](./resources/bugfix-task.md)
   - Read-only exploration / second opinion: [research-task.md](./resources/research-task.md)
   - Post-change code audit (`/poteto-mode` or standalone): [audit-task.md](./resources/audit-task.md)
2. Write the filled specification to `<workspace>/.codex-tasks/<task-id>-spec.md` (e.g., `.codex-tasks/001-auth-middleware-spec.md`).
3. Always keep the rule in the spec forbidding Codex from running `git commit`, `git push`, `git reset --hard`, or `git checkout --` so every modification remains visible in the working tree for your inspection.

### Stage 3: SPAWN (Classify Tier & Dispatch to Local Codex CLI)

#### 3.1 Classify Task Complexity (`--tier`)
Pick the tier matching the subtask's actual engineering difficulty — the launcher script automatically resolves the configured model, reasoning effort, and provider fallback chain from `~/.codex-worker/config.json`:

- `complex`: Multi-file architecture implementation/refactoring, concurrency/state-machine/algorithmic design, hard root-cause bug investigation, or security-critical logic.
- `medium`: Standard feature development, scoped module edits, routine bug fixes, or deep codebase research/audits.
- `simple`: Small single-file edits, boilerplate/type annotations, straightforward unit tests, doc updates, or quick read-only lookups.

*(If the user explicitly names a specific model slug or thinking effort for this task, pass `--model` / `--reasoning-effort` to override the tier config for this single run.)*

#### 3.2 Invoke Launcher
Resolve `<skill-dir>` as the directory containing this `SKILL.md` file, then invoke the launcher matching the host OS:
- **WSL / Linux / macOS (`bash`)** *(primary)*: [run-codex.sh](./scripts/run-codex.sh)
- **Native Windows (`pwsh`)**: [run-codex.ps1](./scripts/run-codex.ps1)

- **Execution Rule**: Because `codex` reads authentication/catalogs from `~/.codex` and connects to the local Magpie gateway or OpenAI API over the network, set `WaitMsBeforeAsync: 10000` when calling `run_command` (and if your `run_command` tool schema exposes a `BypassSandbox` parameter, set `BypassSandbox: true` ONLY on this dispatch command while keeping your own inspection/review commands sandboxed).
- **Async Handling**: Coding tasks often take 30–180 seconds. If the command moves to background after 10 seconds, **stop calling tools and wait** — the system automatically wakes you when the background task finishes. Never poll in a loop.
- **Command Shape** (resolve `<skill-dir>` and `<workspace-abs-path>` to concrete literal paths — avoid `$(...)` or shell variables so user approval prefix-matches cleanly):

```bash
# WSL / Linux / macOS (Bash) — Implementation or Bugfix:
bash "<skill-dir>/scripts/run-codex.sh" --work-dir "<workspace-abs-path>" --spec-file "<workspace-abs-path>/.codex-tasks/<task-id>-spec.md" --summary-file "<workspace-abs-path>/.codex-tasks/<task-id>-summary.md" --sandbox workspace-write --tier medium

# WSL / Linux / macOS (Bash) — Read-only Research / Audit:
bash "<skill-dir>/scripts/run-codex.sh" --work-dir "<workspace-abs-path>" --spec-file "<workspace-abs-path>/.codex-tasks/<task-id>-spec.md" --summary-file "<workspace-abs-path>/.codex-tasks/<task-id>-summary.md" --sandbox read-only --tier simple
```

```powershell
# Native Windows (PowerShell):
pwsh -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>/scripts/run-codex.ps1" -WorkDir "<workspace-abs-path>" -SpecFile "<workspace-abs-path>/.codex-tasks/<task-id>-spec.md" -SummaryFile "<workspace-abs-path>/.codex-tasks/<task-id>-summary.md" -Sandbox workspace-write -Tier medium
```

Optional flags supported by `run-codex.sh` (and `-PascalCase` equivalents in `run-codex.ps1`):
- `--tier <complex|medium|simple>` (`-Tier`): Resolves model, reasoning effort, and provider fallback chain from config.
- `--profile "<name>"` (`-Profile`): Single-run provider-priority profile override (overrides `active_profile` in `config.json`, e.g., `stable-first` or `free-first`).
- `--model "<model-slug>"` (`-Model`): Explicit single-run override (bypasses tier fallback).
- `--reasoning-effort "<level>"` (`-ReasoningEffort`): Explicit single-run thinking effort override (`minimal`, `low`, `medium`, `high`, `xhigh`, `max`, `ultra`).
- `--config "<path>"` (`-ConfigFile`): Explicit path to a custom `config.json`.
- `--no-fallback` (`-NoFallback`): Try only the primary candidate of the selected tier.
- `--resume-last` (`-ResumeLast`): Resumes the previous `codex-worker` session in `--work-dir` (for Stage 5 rework **and** round 2+ read-only re-audits). Uses the exact `session_id` and model slug recorded in `.codex-tasks/.last-run.json` (falling back to Codex's `--last` if no `session_id` was saved), preventing accidental takeover of unrelated manual Codex chats.
- `--session-id "<uuid>"` (`-SessionId`): Resumes a specific Codex session UUID directly instead of reading `.codex-tasks/.last-run.json`.
- `--skip-git-check` (`-SkipGitCheck`): Allows execution outside a Git repository when explicitly requested.
- `--image "<file-path>"` (`-Image`): Attaches reference screenshot/mockup file(s) to the prompt.

#### 3.3 Handling Failover & Dirty-Workspace Aborts
- **Automatic Failover**: If a provider fails before modifying workspace files (quota/rate-limit/5xx/network/model error), `run-codex` automatically switches to the next candidate in the tier's fallback list.
- **Dirty-Workspace Guard**: If a provider fails **after** modifying files in the workspace, `run-codex` intentionally aborts without blindly switching providers so partial edits aren't corrupted. When this happens, inspect `git status` and `git diff` yourself and decide whether to clean/revert or issue a targeted continuation spec.

### Stage 4: REVIEW (Strict Independent Acceptance)
**Never trust Codex's summary at face value.** Perform all three checks yourself (in Standard Sandbox Mode):

1. **Read Worker Summary**: Read `<workspace>/.codex-tasks/<task-id>-summary.md` to understand Codex's claimed changes, test runs, and caveats.
2. **Inspect Actual Diffs**:
   - Run `git status --short` (check for untracked files or unexpected deletions).
   - Run `git diff` (and read new untracked files with `read_file`) to review every changed line against your Stage 2 spec:
     - Did Codex follow the exact architecture and interfaces?
     - Did it touch any forbidden files?
     - Are error handling, types, security, and edge cases properly handled?
3. **Run Independent Verification**: Run the project's test suite, typechecker, or linter yourself to confirm everything passes cleanly.

### Stage 5: VERDICT (Approve or Rework)
- **If Review Fails**:
  1. Write concrete, actionable feedback (exact file paths, line numbers, design deviations, or compiler/test error output) to `<workspace>/.codex-tasks/<task-id>-rework-1.md`.
  2. Dispatch rework by re-running the launcher with `--resume-last` (`-ResumeLast`), pointing `--spec-file` to the rework file and `--summary-file` to `<task-id>-rework-1-summary.md`.
  3. **If the resumed provider is down during rework**: `run-codex` will fail cleanly instead of causing a session mismatch. Re-dispatch **without** `--resume-last` using `--tier` (the rework spec already contains exact file paths and diffs, so a fresh session on a fallback provider can finish it cleanly).
  4. Repeat Stage 4 review. Limit automatic rework to **at most 2 rounds**; if Codex still fails after 2 rounds, halt and report the exact blocker to the user.
- **If Review Passes**:
  Report concisely to the user:
  1. Architectural design summary (and which model/tier executed it);
  2. Files created/modified by Codex;
  3. Your independent review & test verification results;
  4. Remind the user that changes are ready in the working tree for their final look or `git commit`.
---

## pstack Integration & Audit Guardrails

### Default Role in `/poteto-mode`: Independent Read-Only Auditor (`--sandbox read-only`)

- **Trigger:** Invoked automatically inside `/poteto-mode` after native subagents complete substantive code, logic, or config changes and local verification passes (`git diff` non-empty).
- **Spec & Tier:** Author a concise audit spec using [audit-task.md](./resources/audit-task.md) at `.codex-tasks/<task-id>-audit-spec.md`. Run with `--sandbox read-only` and `--tier review` (if `review` is defined in `~/.codex-worker/config.json` or `<workspace>/.codex-tasks/config.json`); otherwise fall back to `--tier complex --reasoning-effort medium`.
- **Multi-round re-audits (cache reuse):** Round 1 of a new task starts a fresh session. Round 2+ re-audits verifying rework fixes on the same task **default to `--resume-last` (`-ResumeLast`)** so Codex reuses the warmed round-1 context and prompt cache instead of paying a fresh cold start. Start a fresh session only for a new task, a blind audit request, a material scope change, or if the resumed run fails.
- **Verdict ownership:** The Antigravity main agent judges every finding on its merits, fixes genuine `Blocker` items via a fresh native subagent (capped at 2 automatic rework rounds), and reports any rejected false positives with brief rationale.

### On-Demand Explicit Delegation (When User Requests Codex)

When explicitly asked by the user to delegate implementation, refactoring, tests, or codebase research to `codex-worker`, keep the Antigravity main agent as Architect, Spec Writer, Translator, and Code Reviewer, and apply this tier mapping:

- **Code writing, UI implementation, tests & E2E (`--sandbox workspace-write`)**:
  - **Complex backend / architecture / hard root-cause bugfix / multi-file refactoring / `perf-issue` / `hillclimb`**: `--tier complex`
  - **Frontend admin pages & UI**: `--tier complex --reasoning-effort medium` (reuses `complex` provider/fallback chain at `medium` reasoning effort)
  - **Standard features, scoped refactoring, frontend pure-logic layer (API/store/types), routine bugfix**: `--tier medium`
  - **Browser E2E tests** (via `wsl-ego-browser`, only when needed; skip E2E by default for backend-only or simple static UI tweaks unless explicitly requested): `--tier medium` (or `--tier simple` for narrow checks)
  - **Simple single-file edits, mechanical renames, unit tests, `comment-sicko` (`/no-comments`)**: `--tier simple`
- **Deep read-only codebase research & standalone audits (`--sandbox read-only`)**:
  - Standalone code review: `--tier review` (or `--tier complex --reasoning-effort medium` if no `review` tier is configured).
  - `/how`, `investigation`, `blast-radius`, large log/trace analysis: `--tier simple` (or `--tier medium` for deep multi-module traces).
  - **Translation rule**: Have Codex write structured facts, file paths, and call chains to `summary.md`. The Antigravity main agent MUST rewrite those findings into clear, natural prose for the user (overriding `/how`'s "do not substantially rewrite" rule).

### Precedence & Guardrails (pstack)

- **Git ownership (overrides pstack worker/feature commit rules)**: Never let Codex run `git commit`, `git push`, `git reset --hard`, or open PRs. All Codex edits stay in the working tree; the Antigravity main agent owns `git diff` review, independent verification, `git commit`, and PR creation.
- **Spec hygiene & doc rule**: Never inline full `pstack` skill or principle docs into `.codex-tasks/<task-id>-spec.md`. Write concise specs with exact goal, interfaces, file boundaries, forbidden edits, and verification commands. Ephemeral files inside `.codex-tasks/` (auto-ignored via `.git/info/exclude`) are runtime handoff files, not project documentation.
- **Sequential writes in one workspace**: Run `codex-worker` write tasks sequentially in the main workspace unless separate `git worktree` paths are explicitly created per worker.
