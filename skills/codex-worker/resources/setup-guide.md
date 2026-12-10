# Codex Worker Setup Guide (Intent-Based One-Click Initialization)

Read and follow this guide **only** when initializing `~/.codex-worker/config.json`, updating budget/model/provider preferences, or troubleshooting missing models.

Goal: Detect the user's real available Codex / Magpie models, translate their high-level budget & provider intent into a validated tiered routing table with provider fallback chains, confirm once, and write `~/.codex-worker/config.json` (or `<workspace>/.codex-tasks/config.json` if the user explicitly asks for a project-only override).

---

## Step 1: Auto-Discover Available Models

Run the discovery script matching the host OS (resolve `<skill-dir>` to the literal path containing `SKILL.md`):

```bash
# WSL / Linux / macOS (Bash):
bash "<skill-dir>/scripts/discover-models.sh" --json
```

```powershell
# Native Windows (PowerShell):
pwsh -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>/scripts/discover-models.ps1" -Json
```

What this reads:
- `$CODEX_HOME/config.toml` (default `~/.codex/config.toml`) → locates `model_catalog_json` (including Magpie's `magpie-models.json` / `magpie-desktop-models.json`, with automatic Windows-to-WSL path translation) or `model_catalog_url`.
- Extracts every visible model's exact CLI `slug` (e.g. `xiao-GPT/gpt-6.2-astra`), `display_name` (e.g. `GPT-6.2 Astra · xiao-GPT`), `provider`, `model_family`, and `supported_reasoning_levels`.

**Hard Rule**:
- **Never** invent or guess a model `slug`. Every `slug` written into `config.json` MUST come from the discovered output (or be explicitly pasted by the user if auto-discovery finds zero models).
- If discovery returns empty (e.g., Codex is not connected to Magpie or uses a custom remote setup without a local catalog), tell the user what paths were checked and ask them to paste the model slugs they want to configure.

---

## Step 2: Load Existing Configuration (Idempotent Re-Runs)

Check if `~/.codex-worker/config.json` already exists (and `<workspace>/.codex-tasks/config.json` if inside a project):
- If it exists, read it so you know the user's current `budget`, tier mappings, and custom provider order.
- Flag any previously configured `slug` that is no longer present in the Step 1 discovered list so it gets cleaned up or replaced during Step 4.

---

## Step 3: Capture Intent with Minimal Questions (1–2 Questions Max)

Do **not** interrogate the user tier-by-tier or provider-by-provider. Infer as much as possible from what the user already said, and only ask what is still missing:

1. **Budget / Reasoning Preset** *(skip if the user already stated their budget or exact mapping)*:
   Present 3 clear presets (name the current preset if re-running):
   - **`economy`（省钱优先）**: Prefer faster/cheaper model families (e.g. `Sol` over `Astra`) and lower reasoning effort (`complex: high` or `medium`, `medium: medium`, `simple: low`); prioritize cheaper providers first.
   - **`balanced`（均衡模式，推荐）**: Strongest family for complex tasks, balanced family for medium/simple (`complex: Astra @ high`, `medium: Sol @ high`, `simple: Sol @ medium`).
   - **`quality`（质量拉满）**: Strongest family and highest supported reasoning effort (`complex: Astra @ xhigh/max`, `medium: Astra @ high`, `simple: Sol @ high`); prioritize most reliable/fastest providers first.

2. **Provider Priority Preference** *(skip if only 1 provider exists, or if the user already stated their preference)*:
   List the discovered providers (e.g. `xiao-GPT`, `agent-GPT`, `jws-0.09`, `jws-0.05`) and ask a single short question:
   - Do you prefer **cheapest first**, **stability/quality first**, or a specific provider order (optionally differing between model families, e.g. Astra prefers `xiao-GPT`, Sol prefers `agent-GPT`)?

---

## Step 4: Compile & Validate the Routing Table

Build the candidate config from Step 1 (discovered models) + Step 3 (user intent):

1. **Group by Model Family**:
   - Identify flagship/heavy families (e.g. `astra`, `pro`, `opus`, `max`) vs. balanced/fast families (e.g. `sol`, `flash`, `mini`, `luna`).
   - If the user has only one model family, use it across all 3 tiers and differentiate via `effort` (`high` / `medium` / `low`).
2. **Validate & Clamp Reasoning Effort**:
   - For every candidate, check `supported_reasoning_levels` from Step 1.
   - Effort ladder: `max` > `xhigh` > `high` > `medium` > `low` > `minimal`.
   - If a target effort is not supported by a specific model, clamp down to the highest supported effort below it (and note it in the preview).
3. **Build Full Fallback Chains**:
   - Within each tier, include **all** discovered providers that serve that tier's model family, ordered by the user's priority preference.
   - Example: if `complex` uses `Astra` and the user has 3 Astra providers (`xiao-GPT`, `agent-GPT`, `jws-0.09`), put all 3 in `tiers.complex.candidates` in priority order so `run-codex` fails over seamlessly.
   - Optional: if the user wants cross-family last-resort fallback (e.g. all Astra providers down → fall back to best Sol provider), append it at the end of `candidates` (you may set a per-candidate `"effort"` override if needed).
4. **Preserve Manual Customizations on Re-Run**:
   - When updating only the budget, shift the `effort` levels while keeping the user's existing provider priority unless they asked to change providers too.

---

## Step 5: Preview & Confirm Once

Show a compact summary table before writing the file:

| Tier | Primary Model (`slug`) | Effort | Fallback Chain |
| :--- | :--- | :--- | :--- |
| `complex` | `xiao-GPT/gpt-6.2-astra` (`GPT-6.2 Astra · xiao-GPT`) | `high` | `agent-GPT` → `jws-0.09` |
| `medium` | `agent-GPT/gpt-6.2-sol` (`GPT-6.2 Sol · agent-GPT`) | `high` | `xiao-GPT` → `jws-0.09` → `jws-0.05` |
| `simple` | `agent-GPT/gpt-6.2-sol` (`GPT-6.2 Sol · agent-GPT`) | `medium` | `xiao-GPT` → `jws-0.09` → `jws-0.05` |

Ask: **"确认按这套配置写入 `~/.codex-worker/config.json` 吗？或者告诉我需要微调哪一行。"**

---

## Step 6: Write Configuration File

Once confirmed, create `~/.codex-worker/` if needed and write `~/.codex-worker/config.json` (overwrite cleanly so re-runs stay idempotent):

```json
{
  "version": 1,
  "budget": "balanced",
  "default_tier": "medium",
  "tiers": {
    "complex": {
      "effort": "high",
      "candidates": [
        { "slug": "xiao-GPT/gpt-6.2-astra", "display": "GPT-6.2 Astra · xiao-GPT" },
        { "slug": "agent-GPT/gpt-6.2-astra", "display": "GPT-6.2 Astra · agent-GPT" },
        { "slug": "jws-0.09/gpt-6.2-astra", "display": "GPT-6.2 Astra · jws-0.09" }
      ]
    },
    "medium": {
      "effort": "high",
      "candidates": [
        { "slug": "agent-GPT/gpt-6.2-sol", "display": "GPT-6.2 Sol · agent-GPT" },
        { "slug": "xiao-GPT/gpt-6.2-sol", "display": "GPT-6.2 Sol · xiao-GPT" },
        { "slug": "jws-0.09/gpt-6.2-sol", "display": "GPT-6.2 Sol · jws-0.09" },
        { "slug": "jws-0.05/gpt-6.2-sol", "display": "GPT-6.2 Sol · jws-0.05" }
      ]
    },
    "simple": {
      "effort": "medium",
      "candidates": [
        { "slug": "agent-GPT/gpt-6.2-sol", "display": "GPT-6.2 Sol · agent-GPT" },
        { "slug": "xiao-GPT/gpt-6.2-sol", "display": "GPT-6.2 Sol · xiao-GPT" },
        { "slug": "jws-0.09/gpt-6.2-sol", "display": "GPT-6.2 Sol · jws-0.09" },
        { "slug": "jws-0.05/gpt-6.2-sol", "display": "GPT-6.2 Sol · jws-0.05" }
      ]
    }
  },
  "fallback": {
    "enabled": true,
    "abort_if_workspace_dirty": true
  }
}
```

Confirm concisely that `~/.codex-worker/config.json` has been saved and takes effect immediately on the next `codex-worker` dispatch.
