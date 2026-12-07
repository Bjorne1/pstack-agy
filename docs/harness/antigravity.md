# pstack in Antigravity

pstack skills use Cursor names. This reference covers Google Antigravity across Antigravity CLI (`agy`), Antigravity App, and Antigravity IDE for this native Antigravity plugin fork. Read this file once per session, then map each Cursor name in a skill with the tables below. `<pstack>` means the folder that holds `skills/` and `docs/`. If a Cursor field has no row, drop it and say so. Never pass a field or value the tool schema rejects.

Install pstack as a native plugin:

- **Global install.** Copy or clone this repository as a real directory into `~/.gemini/config/plugins/pstack/` (do **not** use a Windows Junction or symlink, which the Antigravity UI plugin loader skips), or run `agy plugin install <local-dir>`. Antigravity loads the root `plugin.json`, `rules/AGENTS.md`, bundled skills (including `/pstack-swarm`, renamed from `swarm` to avoid colliding with Antigravity's built-in `/swarm`), and both bundled subagents (`poteto-agent` and `comment-sicko`).
- **Workspace install.** Place the repository in `.agents/plugins/pstack/` or register its parent folder in `<workspace>/.agents/plugins.json`.

## Tools

| Cursor | Antigravity |
| --- | --- |
| `Task` | `invoke_subagent` with `TypeName`, `Role`, `Prompt`, and optional `Model` and `Workspace`. Use `send_message` to message an active or idle subagent, `manage_subagents` to list or kill subagents, `define_subagent` to create a transient subagent, and `run_workflow` for large Python-orchestrated fan-outs. |
| `AskQuestion` | `ask_question`. In headless `agy -p` mode it is absent, so ask in plain text or follow autonomous-run rules. |
| Open a todolist, or copy steps into the todolist tool | Use `update_steps` for lists of 3 to 12 imperative steps. If the checklist has fewer than 3 or more than 12 items, keep the list in your reply and update it at each phase. |
| Run another pstack skill (`/name` or "the **name** skill") | `read_file` on `<pstack>/skills/<name>/SKILL.md` and follow it. Use `pstack-swarm` in place of `swarm`. |
| `/loop` | `schedule` with `DurationSeconds` for a one-shot timer or `CronExpression` for a recurring cron, or the `/schedule` slash command. |
| `control-ui` | Built-in `browser` subagent (`/browser`) for web UI checks, screenshots, and console or network inspection. Use Playwright or CDP where needed. |
| `control-cli` | `run_command`. Use tmux or a PTY for interactive TUIs. |
| `create-skill` | Built-in `agy-customizations` skill (`/agy-customizations`), or follow the Agent Skills format at agentskills.io. |
| `Grep`, `Glob` | Built-in search tools when the session offers them, or `run_command` with `rg`. |

## Subagent fields

| Cursor | Antigravity |
| --- | --- |
| `subagent_type: generalPurpose` | `TypeName: "self"`. It inherits the parent's toolset and system prompt. |
| `poteto-agent` | On a plugin install of this fork, `poteto-agent` loads as a bundled subagent (`TypeName: "poteto-agent"`). Start `Prompt` with `"Read <pstack>/skills/poteto-mode/worker.md before anything else."`, then give the task and `<pstack>/skills/poteto-mode/SKILL.md`'s absolute path. If not registered (for example on a standalone skill install), fall back to `TypeName: "self"` and also instruct it to read `<pstack>/skills/poteto-mode/SKILL.md` in full before any work. |
| `comment-sicko` | On a plugin install, `comment-sicko` loads as a bundled read-only subagent (`TypeName: "comment-sicko"`). Otherwise spawn `TypeName: "self"` with `<pstack>/skills/no-comments/references/comment-sicko.md` verbatim, then the scope. |
| `readonly: true` | `TypeName: "research"`. It runs in a read-only sandbox with no network access. When the task needs MCP tools or network access without file edits, use `TypeName: "self"`, tell it not to edit files, and check `git status` afterward. |
| `readonly: false` | `TypeName: "self"` (or `"poteto-agent"` inside `/poteto-mode` playbooks). Keeps write tools, shell access, and MCP servers. |
| `environment: "cloud"` | `Workspace: "branch"` for an isolated clone, or `Workspace: "share"` for an isolated working copy that shares repository storage. Name the branch or commit the worker checks out. |
| `environment: "local"` | `Workspace: "inherit"` (default). |
| `cloud_base_branch: <b>` | Set `Workspace` to `"branch"` or `"share"`, and tell the subagent to check out `<b>` first. |
| `run_in_background: true` | Omit. `invoke_subagent` always runs in the background and notifies you when it finishes. Do not poll. |
| `resume` | Follow poteto-mode's fresh-subagent default. When the task must reuse an active or idle subagent, message its `conversationId` with `send_message` instead of calling `invoke_subagent`. |
| `file_attachments` | List the file paths in `Prompt`. |

## Models

`invoke_subagent` accepts only four `Model` tiers: `"inherit"`, `"flash_lite"`, `"flash"`, and `"pro"`. Never pass a Cursor slug or an `agy models` slug to `invoke_subagent`.

| Cursor | Antigravity |
| --- | --- |
| `auto` or `inherit-parent` | `Model: "inherit"`, or omit `Model`. |
| Frontier code, judgment, and prose (`claude-opus-*`, `claude-fable-*`, `gemini-4-neon-xhigh`) | `Model: "inherit"` when the parent runs a frontier model, or `Model: "pro"`. |
| Fast or lightweight sweeps, such as transcript slicing | `Model: "flash"` or `Model: "flash_lite"`. |
| The `pstack-models.mdc` rule, `~/.cursor/rules/pstack-models.mdc` | `~/.agents/pstack-models.md`. Read it at task start if it exists. Map each listed model to an Antigravity tier with the rows above. |

For review panels (`arena` and `interrogate`), `invoke_subagent` picks tiers rather than specific vendor slugs. Panel runs give independent perspectives, but they do not guarantee distinct model vendors or a cross-vendor judge. State that limitation and skip vendor-dependent cross-judging unless distinct models actually ran. Run `agy models` to list exact account model slugs. In headless CLI runs, pass a slug with `agy -p --model <slug> --effort <level>`. An explicit `/swarm` session supports per-worker `model` pinning through the `swarm` tool. Call `swarm` only when the user invoked `/swarm` or a swarm is active.

## setup-pstack

`invoke_subagent` selects a tier (`inherit`, `flash_lite`, `flash`, or `pro`), not an `agy models` slug. Follow `setup-pstack` with these rules:

- **Detect.** The detected values for `invoke_subagent` are the four tiers (`inherit`, `flash_lite`, `flash`, `pro`), plus `inherit-parent` and `auto`. Never write Cursor slugs or `agy models` slugs into `~/.agents/pstack-models.md`.
- **Defaults.** Apply the Antigravity `large` / `medium` / `small` tier presets in `skills/setup-pstack/SKILL.md` (or leave roles as `inherit-parent`). Never claim that `~/.agents/pstack-models.md` pins specific vendors on `invoke_subagent`.
- **Write.** Write `~/.agents/pstack-models.md` with no frontmatter, starting at the `#` comment lines, including `# defaults: 3` and `# budget`, overwriting the whole file.

## Paths

| Cursor | Antigravity |
| --- | --- |
| `.cursor/skills/` | `.agents/skills/` at the workspace root and ancestor directories up to the repository root (`.agent/skills/` is legacy). |
| `~/.cursor/skills/` | `~/.gemini/config/skills/`, shared by Antigravity App and Antigravity CLI. Antigravity CLI also reads `~/.gemini/antigravity-cli/skills/` and `~/.gemini/skills/`. |
| `~/.cursor/plugins/`, `.cursor-plugin/plugin.json` | `~/.gemini/config/plugins/` for global installs or `.agents/plugins/` for workspace installs. Plugin manifests use `plugin.json` or `.antigravity-plugin/plugin.json`. |
| `.cursor/rules/*.mdc`, always-applied rules | Use `AGENTS.md` or `GEMINI.md` for always-on rules with no frontmatter, or `~/.gemini/AGENTS.md` and `~/.gemini/config/AGENTS.md` globally. Rule files also live in `.agents/rules/*.md` (workspace) and `~/.gemini/config/rules/*.md` (global) with YAML frontmatter (`trigger` set to `always_on`, `model_decision`, `glob`, or `manual`). Antigravity ignores `.mdc` files. |
| Custom subagents (`agents/*.md`) | `.agents/agents/<name>.md` for workspace agents, `~/.gemini/config/agents/<name>.md` for global agents, or `<plugin>/agents/<name>.md` for plugin agents. |
| `https://github.com/cursor/plugins/blob/main/pstack/<path>` | `<pstack>/<path>` when that file exists locally. Read the local copy and never fetch it. Give the user the URL when they need a link. |
| Transcripts in `~/.cursor/projects/<slug>/agent-transcripts/` | `<appDataDir>/brain/<conversation-id>/.system_generated/logs/transcript.jsonl` (compact) and `transcript_full.jsonl` (full). `<appDataDir>` is `~/.gemini/antigravity-cli` for Antigravity CLI or `~/.gemini/antigravity` for Antigravity App and Antigravity IDE. Run `agy conversations list` to list saved conversations. Read only the active workspace's sessions. |

## Cursor-only features

Antigravity has no Cursor Automations, Bugbot, Cursor cloud agents dashboard, or built-in PR tool. When a step needs one, put one line in your reply, `Skipped in Antigravity: <step>. <reason>.`, then go on to the next step. Do not stop, ask, or retry. When a later step needs what the skipped step made, such as a URL or a key, leave a placeholder and name it in the line.

| Cursor | Antigravity |
| --- | --- |
| Cursor Automations: routines, `update_state` routine calls, `api2.cursor.sh/automations` webhooks, routine wakes, and `SendToUser` secret requests | Skip with the line. |
| Bugbot | Bugbot comments on a GitHub PR are ordinary review threads, so triage them with `gh`. Skip a step that starts, waits for, or configures Bugbot. |
| Cursor cloud agents | `environment: "cloud"` maps to `Workspace: "branch"` or `"share"`, as in Subagent fields. Skip a step that needs Cursor's cloud dashboard or machine. |
| A built-in PR tool | Use the forge command that the step gives, such as `gh pr create`. That is not a skip, so write no line. |
