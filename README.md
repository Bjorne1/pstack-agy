# pstack for Antigravity

> If you want to go fast, go deep first.

An **Antigravity-native plugin** adapted from the official [pstack](https://github.com/cursor/plugins/tree/main/pstack) repository by [Lauren Tan (Poteto)](https://x.com/poteto). It packages 60 skills (24 engineering principles + 36 workflow skills), 22 playbooks, and 2 specialized subagents (`poteto-agent`, `comment-sicko`) for rigorous, verifiable engineering in Google Antigravity (CLI, App, and IDE).

## Install (Antigravity)

### 1. Clone this repository

```bash
git clone https://github.com/zlingsen7/pstack.git
```

### 2. Install as a plugin

- **Global install (recommended):**
  Run the Antigravity CLI against the cloned directory:
  ```bash
  agy plugin install ./pstack
  ```
  Or copy the `pstack` folder **as a real directory** to `~/.gemini/config/plugins/pstack/` (Windows: `%USERPROFILE%\.gemini\config\plugins\pstack\`).
  > **Windows note:** Do **not** use a Windows Junction or symlink — the Antigravity UI plugin loader skips linked directories.

- **Workspace install:**
  Place the folder at `<workspace>/.agents/plugins/pstack/`, or register its parent directory in `<workspace>/.agents/plugins.json`:
  ```json
  {
    "entries": [
      { "path": "../shared-plugins" }
    ]
  }
  ```

### 3. Verify & configure

1. Confirm the plugin is loaded and enabled:
   ```bash
   agy plugin list
   ```
2. In an Antigravity conversation, run [`/setup-pstack`](./skills/setup-pstack/SKILL.md) to configure per-role model tiers (`inherit`, `pro`, `flash`, `flash_lite`) in `~/.agents/pstack-models.md`.
3. Start using [`/poteto-mode`](./skills/poteto-mode/SKILL.md) for any non-trivial task, or ask [`/poteto-help`](./skills/poteto-help/SKILL.md) if you are unsure which skill fits.

New to `pstack`? Start with the [pstack guide](./docs/guide/README.md).

## What Is Adapted for Antigravity

Full tool, subagent, model, and path mappings live in [docs/harness/antigravity.md](./docs/harness/antigravity.md).

- **Native Plugin Bundle:** Root [plugin.json](./plugin.json) and [rules/AGENTS.md](./rules/AGENTS.md) follow Antigravity's native plugin schema.
- **Bundled Subagents:** [agents/poteto-agent.md](./agents/poteto-agent.md) and [agents/comment-sicko.md](./agents/comment-sicko.md) declare native Antigravity subagent tools (`subagent: true`, `mainAgent: false`).
- **Harness Mapping:** Maps Cursor workflows to Antigravity primitives (`invoke_subagent` with `Workspace: "share"` / `"branch"`, `ask_question`, `update_steps`, `schedule`, built-in `browser`, `run_command`, and `agy-customizations`).
- **Swarm Naming:** Renamed `/swarm` to [`/pstack-swarm`](./skills/pstack-swarm/SKILL.md) so it does not collide with Antigravity's built-in `/swarm` message-board tool.
- **Model Tiers:** [`/setup-pstack`](./skills/setup-pstack/SKILL.md) configures Antigravity's four subagent tiers (`inherit`, `pro`, `flash`, `flash_lite`) in `~/.agents/pstack-models.md`.
- **Cursor-Only Features Skipped:** Cursor Automations ([`automations/benny/`](./automations/benny/)), Bugbot triggers, `cursor-team-kit` (`/deslop`, `control-cli`, `control-ui`), and webhook routines are not applicable to Antigravity and are cleanly skipped when encountered.

## Usage

Use [`/poteto-mode`](./skills/poteto-mode/SKILL.md) at the start of a task. It matches your request to one of 22 playbooks, initializes a step checklist via `update_steps`, delegates to specialized skills/subagents as needed, and verifies results against the real artifact before reporting completion.

```text
/poteto-mode Fix the failing tests and prove the fix against the real artifact
```

```text
/poteto-mode This PR has a subtle bug where scroll drifts every 750ms even when idle. Repro first, then fix and verify.
```

<details>
<summary>The 22 playbooks</summary>

| Playbook | Purpose |
|---|---|
| [investigation](./skills/poteto-mode/playbooks/investigation.md) | Read-only deep dive: how X works, why Y was built this way, verified with code and git history. |
| [bug fix](./skills/poteto-mode/playbooks/bug-fix.md) | Reproduce a defect, root-cause it, and fix with runtime evidence. |
| [perf](./skills/poteto-mode/playbooks/perf-issue.md) | Trace measured slowness and improve it against a baseline. |
| [hillclimb](./skills/poteto-mode/playbooks/hillclimb.md) | Sustained, scientific improvement of one metric against a target with before/after measurement. |
| [runtime forensics](./skills/poteto-mode/playbooks/runtime-forensics.md) | Diagnose a live symptom (leak, idle-CPU spin, glitch) from instrumentation. |
| [trace forensics](./skills/poteto-mode/playbooks/trace-forensics.md) | Diagnose a captured profiling artifact (`cpuprofile`, trace, spindump, heap snapshot). |
| [feature](./skills/poteto-mode/playbooks/feature.md) | New or changed behavior, built from a named data shape. |
| [refactoring](./skills/poteto-mode/playbooks/refactoring.md) | Behavior-preserving change to structure or shape. |
| [prototype](./skills/poteto-mode/playbooks/prototype.md) | Throwaway sketches to make a design or behavioral decision cheaply by observing it. |
| [visual parity](./skills/poteto-mode/playbooks/visual-parity.md) | Pixel-exact UI equivalence between two implementations. |
| [authoring a skill](./skills/poteto-mode/playbooks/authoring-a-skill.md) | Writing or editing a `SKILL.md`. |
| [eval](./skills/poteto-mode/playbooks/eval.md) | Blinded evaluation of how a skill or prompt change affects agent behavior. |
| [babysit](./skills/poteto-mode/playbooks/babysit.md) | Drive a PR or stack to merge-ready: conflicts, review threads, CI. |
| [shipping](./skills/poteto-mode/playbooks/shipping.md) | Independently verify a green stack and land bottom-up. |
| [autonomous run](./skills/poteto-mode/playbooks/autonomous-run.md) | Drive a long task to completion without stopping. |
| [autopilot-full](./skills/poteto-mode/playbooks/autopilot-full.md) | Run independent PRs to merged with one owner per PR and fresh verification. |
| [autopilot-stack](./skills/poteto-mode/playbooks/autopilot-stack.md) | Build and verify stacked PRs for operator review and landing. |
| [session pickup](./skills/poteto-mode/playbooks/session-pickup.md) | Resume or take over a prior agent's in-flight work. |
| [pause safely](./skills/poteto-mode/playbooks/pause-safely.md) | Suspend in-flight work cleanly so it can be resumed later. |
| [multi-phase plan](./skills/poteto-mode/playbooks/multi-phase-plan.md) | Work spanning multiple phases or stacked PRs. |
| [worktree cleanup](./skills/poteto-mode/playbooks/worktree-cleanup.md) | Reclaim disk by pruning merged or abandoned worktrees safely. |
| [opening a pr](./skills/poteto-mode/playbooks/opening-a-pr.md) | Open a ready PR from small ordered commits with a briefing-style body. |

</details>

## Skills

[`/poteto-mode`](./skills/poteto-mode/SKILL.md) automatically invokes most of these when needed. You can also invoke any skill directly with `/<skill-name>`:

```text
/how Explain the architecture and data flow of this module
```

```text
/interrogate Review this diff and only report issues proven by execution
```

<details>
<summary>All 36 workflow skills</summary>

| Skill | Use it when |
|---|---|
| [`/poteto-mode`](./skills/poteto-mode/SKILL.md) | Default entry point for any non-trivial engineering task. |
| [`/poteto-help`](./skills/poteto-help/SKILL.md) | You're new to pstack or unsure which skill, playbook, or principle fits. |
| [`/setup-pstack`](./skills/setup-pstack/SKILL.md) | Configure Antigravity model tiers per role in `~/.agents/pstack-models.md`. |
| [`/in-your-own-words`](./skills/in-your-own-words/SKILL.md) | Have the agent play back your goal and the problem before starting. |
| [`/sharpen`](./skills/sharpen/SKILL.md) | Deepen a prompt before running it (methods, tools, outside verification). |
| [`/reframe`](./skills/reframe/SKILL.md) | Clarify and name an ambiguous problem using precise domain terms. |
| [`/how`](./skills/how/SKILL.md) | Walkthrough of how a subsystem works. |
| [`/why`](./skills/why/SKILL.md) | Understand why something was built a certain way from git history and PRs. |
| [`/recall`](./skills/recall/SKILL.md) | Rebuild recent context on a topic from chat history and repository state. |
| [`/ketchup`](./skills/ketchup/SKILL.md) | Summarize what changed since your last message and list decisions waiting on you. |
| [`/ketchup-video`](./skills/ketchup-video/SKILL.md) | Turn a `/ketchup` catch-up into a short subtitled slide video. |
| [`/blast-radius`](./skills/blast-radius/SKILL.md) | Analyze what else a small-looking change could break, proven by running code. |
| [`/architect`](./skills/architect/SKILL.md) | Settle caller usage, types, and module boundaries before writing code. |
| [`/arena`](./skills/arena/SKILL.md) | Run N parallel attempts at the same task and synthesize the best parts. |
| [`/pstack-swarm`](./skills/pstack-swarm/SKILL.md) | Fan out N parallel workers across independent slices and aggregate one report. |
| [`/interrogate`](./skills/interrogate/SKILL.md) | Stress-test a diff with independent reviewers, keeping only proven findings. |
| [`/automate-me`](./skills/automate-me/SKILL.md) | Draft your own `<your-name>-mode` skill from how you actually work. |
| [`/make-bot-ui`](./skills/make-bot-ui/SKILL.md) | Build a webhook dashboard UI (Cursor/Tailscale specific). |
| [`/reflect`](./skills/reflect/SKILL.md) | Capture lessons from a completed task as a skill improvement. |
| [`/correct`](./skills/correct/SKILL.md) | Mine repeated mistakes and encode fixes in architecture, types, lint, CI, or tests. |
| [`/no-prose`](./skills/no-prose/SKILL.md) | Cut agent-facing markdown bloat by replacing prose with structural checks. |
| [`/teach`](./skills/teach/SKILL.md) | Build understanding of a change or subsystem diagram by diagram (`how` + `why`). |
| [`/tdd`](./skills/tdd/SKILL.md) | Write a failing test first, then implement the fix. |
| [`/benchmark-checklist`](./skills/benchmark-checklist/SKILL.md) | Vet benchmark measurements, limiters, tuning, and variance before reporting. |
| [`/no-comments`](./skills/no-comments/SKILL.md) | Audit and strip unnecessary comments via Comment Sicko before review. |
| [`/typescript-best-practices`](./skills/typescript-best-practices/SKILL.md) | Ground `type-system-discipline` in concrete TypeScript syntax. |
| [`/figure-it-out`](./skills/figure-it-out/SKILL.md) | Design a rigorous, auditable playbook when no bundled playbook fits. |
| [`/show-me-your-work`](./skills/show-me-your-work/SKILL.md) | Log a reviewable decision trail to a TSV file. |
| [`/create-verification-skill`](./skills/create-verification-skill/SKILL.md) | Generate a project-local scripted verification skill with a feature map. |
| [`/maintain-verification-skill`](./skills/maintain-verification-skill/SKILL.md) | Sync a verification skill's feature map when the app changes. |
| [`/create-formal-verification-skill`](./skills/create-formal-verification-skill/SKILL.md) | Generate a formal verification skill (TLA+, Lean, etc.) for subtle invariants. |
| [`/maintain-formal-verification-skill`](./skills/maintain-formal-verification-skill/SKILL.md) | Keep formal models and harnesses aligned with code changes. |
| [`/statechart`](./skills/statechart/SKILL.md) | Check a TLA+ model and render user-visible states as a Mermaid statechart. |
| [`/unslop`](./skills/unslop/SKILL.md) | Remove AI writing tells from prose and replies. |
| [`/bro`](./skills/bro/SKILL.md) | Restate the last message in plain human language without jargon. |
| [`/technical-writing`](./skills/technical-writing/SKILL.md) | Layered documentation standard (Diátaxis + Google dev style + STE + Global English). |

</details>

## Subagents

- [`poteto-agent`](./agents/poteto-agent.md): Delegate wrapper spawned by playbooks; reads `poteto-mode` and its inline principles index before doing work.
- [`comment-sicko`](./agents/comment-sicko.md): Read-only comment reviewer invoked by [`/no-comments`](./skills/no-comments/SKILL.md).

## Principles

Twenty-four engineering principles indexed inline by `poteto-mode` and available as standalone skills:

<details>
<summary>All 24 principles</summary>

| Principle | Group | Rule |
|---|---|---|
| [laziness-protocol](./skills/principle-laziness-protocol/SKILL.md) | core | Bias toward deletion and the smallest change that solves the problem. |
| [foundational-thinking](./skills/principle-foundational-thinking/SKILL.md) | core | Get core types, data structures, and concurrent invariants right before writing logic. |
| [redesign-from-first-principles](./skills/principle-redesign-from-first-principles/SKILL.md) | core | Redesign as if the requirement were a foundational assumption from day one. |
| [attack-the-premise](./skills/principle-attack-the-premise/SKILL.md) | core | When two or more fixes sharing one premise fail the same gate, test the premise directly. |
| [subtract-before-you-add](./skills/principle-subtract-before-you-add/SKILL.md) | core | Remove dead weight, redundant validators, and stub references first. |
| [minimize-reader-load](./skills/principle-minimize-reader-load/SKILL.md) | core | Collapse one-caller wrappers, reduce indirection, and shrink mutable scope. |
| [outcome-oriented-execution](./skills/principle-outcome-oriented-execution/SKILL.md) | core | Converge on the target architecture instead of preserving throwaway compatibility layers. |
| [experience-first](./skills/principle-experience-first/SKILL.md) | core | Choose user delight over implementation convenience; ship fewer polished features. |
| [exhaust-the-design-space](./skills/principle-exhaust-the-design-space/SKILL.md) | core | Build 2–3 competing prototypes and compare side by side before committing. |
| [build-the-lever](./skills/principle-build-the-lever/SKILL.md) | core | Build repeatable tools (codemods, scripts, generators, verification skills) instead of manual sweeps. |
| [model-the-domain](./skills/principle-model-the-domain/SKILL.md) | architecture | Encode the domain in a data structure instead of scattered conditionals. |
| [boundary-discipline](./skills/principle-boundary-discipline/SKILL.md) | architecture | Concentrate guards at system boundaries; keep internal business logic pure. |
| [type-system-discipline](./skills/principle-type-system-discipline/SKILL.md) | architecture | Make illegal states unrepresentable, brand primitives, parse at boundaries, exhaust variants. |
| [make-operations-idempotent](./skills/principle-make-operations-idempotent/SKILL.md) | architecture | Converge to the same end state regardless of partial prior runs. |
| [migrate-callers-then-delete-legacy-apis](./skills/principle-migrate-callers-then-delete-legacy-apis/SKILL.md) | architecture | Migrate callers and delete legacy APIs in the same wave. |
| [separate-before-serializing-shared-state](./skills/principle-separate-before-serializing-shared-state/SKILL.md) | architecture | Eliminate shared state first; serialize structurally only when sharing is an invariant. |
| [prove-it-works](./skills/principle-prove-it-works/SKILL.md) | verification | Verify against the real artifact, not a proxy, self-report, or "it compiles". |
| [fix-root-causes](./skills/principle-fix-root-causes/SKILL.md) | verification | Trace symptoms back to the first place the system went wrong and fix it there. |
| [sequence-verifiable-units](./skills/principle-sequence-verifiable-units/SKILL.md) | verification | Break work into small units ending in verifiable states ordered for reviewers. |
| [test-behavior-not-implementation](./skills/principle-test-behavior-not-implementation/SKILL.md) | verification | Assert observable user behavior so tests survive internal refactors. |
| [explain-the-number](./skills/principle-explain-the-number/SKILL.md) | verification | Explain what limits a measured speedup, regression, or benchmark before trusting it. |
| [guard-the-context-window](./skills/principle-guard-the-context-window/SKILL.md) | delegation | Route bulk work to subagents; keep concise summaries in the main thread. |
| [never-block-on-the-human](./skills/principle-never-block-on-the-human/SKILL.md) | delegation | Proceed, present the result, and reserve confirmation for irreversible actions. |
| [encode-lessons-in-structure](./skills/principle-encode-lessons-in-structure/SKILL.md) | meta | Encode rules as lints, metadata flags, runtime checks, or scripts instead of prose. |

</details>

## Customize It

- **Model selection:** Run [`/setup-pstack`](./skills/setup-pstack/SKILL.md) to override default Antigravity tiers in `~/.agents/pstack-models.md`.
- **Personal workflow:** Run [`/automate-me`](./skills/automate-me/SKILL.md) to generate your own `-mode` skill routed through `pstack`.

## Using Skills Outside Antigravity

Each skill under `skills/<name>/SKILL.md` follows the open [Agent Skills](https://agentskills.io) format and can also be copied or installed into other compatible agents.

## Credits & License

- Adapted for Google Antigravity in [zlingsen7/pstack](https://github.com/zlingsen7/pstack).
- Based on the official `pstack` plugin created by [Lauren Tan (Poteto)](https://x.com/poteto) ([cursor/plugins/pstack](https://github.com/cursor/plugins/tree/main/pstack)).
- Licensed under the [MIT License](./LICENSE).
