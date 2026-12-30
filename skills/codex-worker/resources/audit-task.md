# Read-Only Code Audit Task: {{TASK_ID}}

## 1. Goal & Scope
- **Task Goal**: {{ONE_LINE_GOAL}}
- **Changed / Target Files**:
  - `path/to/file`
- **Key Invariants & Constraints**:
  - {{INVARIANT_OR_EDGE_CASE}}

## 2. Audit Instructions
- **Mode**: Read-only (`--sandbox read-only`). Do NOT modify any files or run git write commands.
- Inspect `git status --short` and `git diff` (plus any new untracked or related files listed above) directly against the goal and invariants.
- Focus on correctness, edge cases, regressions, invariant violations, security/transaction boundaries, and blast radius. Ignore stylistic nitpicks unless they hide bugs.

## 3. Required Output Format
1. **Verdict**: Exactly one of `PASS`, `PASS_WITH_NOTES`, or `FAIL`.
2. **Blockers** *(required for `FAIL`; omit if none)*:
   - `[file:line]` — Concrete bug or invariant violation, impact, and minimal fix direction.
3. **Minor / Notes** *(optional)*:
   - `[file:line]` — Non-blocking observation or follow-up risk.
