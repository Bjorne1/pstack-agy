# Bugfix Task Specification: {{TASK_ID}}

## 1. Symptom & Reproduction
- **Observed Bug**: <!-- Describe failing behavior, error message, or stack trace -->
- **Expected Behavior**: <!-- Describe exact expected behavior -->
- **Reproduction Command / Scenario**:
  ```text
  {{REPRO_COMMAND}}
  ```

## 2. Root-Cause Hypothesis & Scope
- **Suspected Location(s)**:
  - `path/to/file` (around function/lines ...)
- **Strict Constraints**:
  - Keep the fix minimal, targeted, and surgical — do NOT bundle unrelated refactoring or formatting sweeps.
  - Add or update a regression test covering this exact bug.
  - Do NOT run `git commit`, `git push`, `git reset --hard`, or `git checkout --`, and do NOT touch `.codex-tasks/`. Leave changes in the working tree for review.
  - If truly blocked by contradiction or missing context, stop without speculative edits and report the exact blocker in your summary.
  - Execute directly without spawning redundant subagents unless explicitly requested above.

## 3. Fix Plan
1. Confirm the root cause in code (if the actual root cause differs from the hypothesis above, fix the real root cause and explain clearly in your summary).
2. Apply the minimal fix: ...
3. Add/update regression test in: ...

## 4. Verification
Run and ensure all pass:
```text
{{VERIFY_COMMANDS}}
```

## 5. Required Final Summary Format
1. **Confirmed Root Cause**: File, line, and mechanism of the defect.
2. **Fix & Regression Test**: Summary of code changes and test added.
3. **Verification Results**: Output summary of test runs.
