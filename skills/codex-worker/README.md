# antigravity-codex-worker

**Use Gemini / Claude Opus in Google Antigravity as your Chief Architect & Code Reviewer, while delegating sandboxed implementation to your local OpenAI Codex CLI (`codex exec`) — with automatic Magpie model discovery, intent-based tiered routing, and safe provider failover.**

**在 Google Antigravity 中用 Gemini / Claude Opus 担任架构师与代码审查员，通过标准化任务契约指挥本地 OpenAI Codex CLI 在沙盒中写代码；原生适配 WSL + Magpie 多服务商场景，支持模型自动探测、一键按意图初始化预算/思考强度、以及脚本层自动容灾切换。**

---

## What's New: Magpie Multi-Provider & Tiered Routing

1. **Auto-Discovery from Magpie Catalog (`scripts/discover-models.sh` / `.ps1`)**:
   - Reads `$CODEX_HOME/config.toml` → resolves `model_catalog_json` (`magpie-models.json` / `magpie-desktop-models.json`, including Windows-to-WSL path translation) or `model_catalog_url`.
   - Extracts every visible model's exact CLI `slug`, `display_name`, provider, model family, and `supported_reasoning_levels`.
2. **One-Click Intent-Based Setup (`resources/setup-guide.md`, lazy-loaded)**:
   - Just say *"初始化 codex-worker 配置，预算均衡，Astra 优先 xiao-GPT，Sol 优先 agent-GPT"* (or pick from `economy` / `balanced` / `quality`).
   - Compiles your intent into a validated `~/.codex-worker/config.json` (never mutating `~/.codex/config.toml` so Magpie's sync never overwrites your rules).
3. **Semantic Tier Dispatch (`--tier complex|medium|simple`)**:
   - Antigravity only classifies task difficulty; `run-codex.sh` / `run-codex.ps1` deterministically resolves the model slug, reasoning effort, and provider fallback chain.
4. **Safe Script-Level Failover + Dirty-Workspace Guard**:
   - Automatically rotates to the next provider in the tier's `candidates` list if an upstream fails while the workspace is still clean.
   - Immediately aborts failover if files were already modified mid-run, handing the diff cleanly back to Antigravity.
   - Records the winning model in `.codex-tasks/.last-run.json` so Stage 5 `--resume-last` rework pins the exact session model.

---

## Installation

### WSL / Linux / macOS (Recommended)
```bash
# Global install (available in all projects)
cp -r antigravity-codex-worker ~/.gemini/config/skills/codex-worker
chmod +x ~/.gemini/config/skills/codex-worker/scripts/*.sh
```

### Native Windows (PowerShell)
```powershell
Copy-Item -Recurse antigravity-codex-worker "$HOME\.gemini\config\skills\codex-worker"
```

---

## Quick Start (WSL + Magpie)

1. **Test model discovery** (optional sanity check):
   ```bash
   bash ~/.gemini/config/skills/codex-worker/scripts/discover-models.sh
   ```
2. **Initialize in Antigravity chat**:
   - *"帮我初始化一下 codex-worker 的模型配置，预算选均衡模式。"*
   - Antigravity will detect all your Magpie models, show the 3-tier routing & fallback table, and write `~/.codex-worker/config.json` after you confirm.
3. **Delegate coding naturally**:
   - *"用 codex-worker 设计并发调度器的方案，确认后派发给 Codex 实现并帮我审 diff + 跑测试。"*

---

## Repository Structure
```text
codex-worker/
├── SKILL.md                        # Orchestration, tier classification & 5-stage review protocol
├── resources/
│   ├── setup-guide.md              # Lazy-loaded one-click intent-based configuration wizard
│   ├── implementation-task.md      # Feature & refactoring spec template
│   ├── bugfix-task.md              # Root-cause & surgical bugfix template
│   └── research-task.md            # Read-only audit & exploration template
├── scripts/
│   ├── discover-models.sh          # WSL / Linux / macOS Magpie & Codex catalog discovery
│   ├── discover-models.ps1         # Windows PowerShell catalog discovery
│   ├── run-codex.sh                # WSL / Linux / macOS headless launcher with --tier & safe failover
│   └── run-codex.ps1               # Windows PowerShell headless launcher with -Tier & safe failover
└── LICENSE                         # MIT License
```
