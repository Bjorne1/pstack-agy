#!/usr/bin/env bash
set -euo pipefail

SPEC_FILE=""
SUMMARY_FILE=""
WORK_DIR="$(pwd)"
SANDBOX="workspace-write"
MODEL=""
REASONING_EFFORT=""
TIER=""
PROFILE=""
CONFIG_FILE=""
NO_FALLBACK=0
RESUME_LAST=0
SESSION_ID=""
SKIP_GIT_CHECK=0
IMAGES=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --spec-file)        SPEC_FILE="$2"; shift 2 ;;
    --summary-file)     SUMMARY_FILE="$2"; shift 2 ;;
    --work-dir)         WORK_DIR="$2"; shift 2 ;;
    --sandbox)          SANDBOX="$2"; shift 2 ;;
    --model)            MODEL="$2"; shift 2 ;;
    --reasoning-effort) REASONING_EFFORT="$2"; shift 2 ;;
    --tier)             TIER="$2"; shift 2 ;;
    --profile)          PROFILE="$2"; shift 2 ;;
    --config)           CONFIG_FILE="$2"; shift 2 ;;
    --no-fallback)      NO_FALLBACK=1; shift ;;
    --resume-last)      RESUME_LAST=1; shift ;;
    --session-id)       SESSION_ID="$2"; shift 2 ;;
    --skip-git-check)   SKIP_GIT_CHECK=1; shift ;;
    --image)            IMAGES+=("$2"); shift 2 ;;
    *)
      echo "[CODEX-WORKER] Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if [[ -z "$SPEC_FILE" || -z "$SUMMARY_FILE" ]]; then
  echo "[CODEX-WORKER] --spec-file and --summary-file are required." >&2
  exit 2
fi

if command -v codex >/dev/null 2>&1; then
  CODEX_BIN="$(command -v codex)"
elif [[ -x "$HOME/.codex/packages/standalone/current/bin/codex" ]]; then
  CODEX_BIN="$HOME/.codex/packages/standalone/current/bin/codex"
else
  echo "[CODEX-WORKER] Could not locate codex executable in PATH." >&2
  exit 127
fi

if [[ ! -d "$WORK_DIR" ]]; then
  echo "[CODEX-WORKER] Work directory does not exist: $WORK_DIR" >&2
  exit 2
fi
if [[ ! -s "$SPEC_FILE" ]]; then
  echo "[CODEX-WORKER] Spec file missing or empty: $SPEC_FILE" >&2
  exit 2
fi

mkdir -p "$(dirname "$SUMMARY_FILE")"
rm -f "$SUMMARY_FILE"

if [[ -d "$WORK_DIR/.git" && -f "$WORK_DIR/.git/info/exclude" ]]; then
  if ! grep -qxF ".codex-tasks/" "$WORK_DIR/.git/info/exclude"; then
    printf "\n# Antigravity codex-worker task artifacts\n.codex-tasks/\n" >> "$WORK_DIR/.git/info/exclude"
  fi
fi

# Resolve config file (explicit > project-local > global)
RESOLVED_CONFIG=""
if [[ -n "$CONFIG_FILE" ]]; then
  if [[ ! -f "$CONFIG_FILE" ]]; then
    echo "[CODEX-WORKER] Specified --config file not found: $CONFIG_FILE" >&2
    exit 2
  fi
  RESOLVED_CONFIG="$CONFIG_FILE"
elif [[ -f "$WORK_DIR/.codex-tasks/config.json" ]]; then
  RESOLVED_CONFIG="$WORK_DIR/.codex-tasks/config.json"
elif [[ -f "$HOME/.codex-worker/config.json" ]]; then
  RESOLVED_CONFIG="$HOME/.codex-worker/config.json"
fi

LAST_RUN_FILE="$WORK_DIR/.codex-tasks/.last-run.json"

# Build candidate execution plan: \x1f-separated lines of: slug<US>effort<US>display
PLAN_LINES=()
ABORT_IF_DIRTY=1
RESOLVED_TIER="$TIER"
RESOLVED_PROFILE="$PROFILE"
RESUME_TARGET_ID="$SESSION_ID"

if [[ "$RESUME_LAST" -eq 1 && -z "$RESUME_TARGET_ID" && -f "$LAST_RUN_FILE" ]] && command -v python3 >/dev/null 2>&1; then
  RESUME_TARGET_ID="$(python3 - "$LAST_RUN_FILE" << 'PYEOF'
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    print(str(d.get("session_id") or "").strip())
except Exception:
    pass
PYEOF
)"
fi

if [[ -n "$MODEL" ]]; then
  # Explicit --model always takes highest precedence (single candidate, no fallback)
  PLAN_LINES+=("${MODEL}"$'\x1f'"${REASONING_EFFORT}"$'\x1f'"${MODEL}")
elif [[ ("$RESUME_LAST" -eq 1 || -n "$SESSION_ID") && -f "$LAST_RUN_FILE" ]] && command -v python3 >/dev/null 2>&1; then
  # Pin the exact model from the previous successful run to avoid session provider/model mismatch
  PINNED="$(python3 - "$LAST_RUN_FILE" "$REASONING_EFFORT" "$SESSION_ID" << 'PYEOF'
import json, sys
try:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    req_sid = sys.argv[3].strip()
    saved_sid = str(d.get("session_id") or "").strip()
    if req_sid and saved_sid and req_sid != saved_sid:
        sys.exit(0)
    slug = str(d.get("slug") or "")
    effort = sys.argv[2] or str(d.get("effort") or "")
    display = str(d.get("display") or slug)
    print(f"{slug}\x1f{effort}\x1f{display}")
except Exception:
    pass
PYEOF
)"
  if [[ -n "$PINNED" ]]; then
    PLAN_LINES+=("$PINNED")
  elif [[ "$RESUME_LAST" -eq 1 ]]; then
    PLAN_LINES+=(""$'\x1f'"${REASONING_EFFORT}"$'\x1f'"(default)")
  fi
fi

if [[ "${#PLAN_LINES[@]}" -eq 0 && -n "$RESOLVED_CONFIG" ]]; then
  if ! command -v python3 >/dev/null 2>&1; then
    echo "[CODEX-WORKER] python3 is required to parse config file: $RESOLVED_CONFIG" >&2
    exit 127
  fi
  PLAN_RAW="$(python3 - "$RESOLVED_CONFIG" "$TIER" "$REASONING_EFFORT" "$NO_FALLBACK" "$PROFILE" << 'PYEOF'
import json, sys

cfg_path, req_tier, req_effort, no_fb, req_profile = (
    sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1", sys.argv[5].strip()
)
try:
    cfg = json.load(open(cfg_path, encoding="utf-8"))
except Exception as e:
    print(f"ERROR: Failed to parse {cfg_path}: {e}", file=sys.stderr)
    sys.exit(2)

tiers = cfg.get("tiers") or {}
profiles = cfg.get("profiles") or {}
profile_name = req_profile or str(cfg.get("active_profile") or "").strip()
provider_order = None

if profile_name:
    if profile_name not in profiles:
        avail = ", ".join(profiles.keys()) or "(none)"
        print(f"ERROR: Profile '{profile_name}' not found in {cfg_path}. Available: {avail}", file=sys.stderr)
        sys.exit(2)
    prof_val = profiles[profile_name]
    if isinstance(prof_val, list):
        provider_order = [str(p).strip().lower() for p in prof_val if str(p).strip()]
    elif isinstance(prof_val, dict):
        if isinstance(prof_val.get("tiers"), dict):
            tiers = prof_val["tiers"]
        elif isinstance(prof_val.get("providers"), list):
            provider_order = [str(p).strip().lower() for p in prof_val["providers"] if str(p).strip()]

tier_name = req_tier or cfg.get("default_tier") or "medium"
if tier_name not in tiers:
    print(f"ERROR: Tier '{tier_name}' not found in {cfg_path}. Available: {', '.join(tiers.keys())}", file=sys.stderr)
    sys.exit(2)

tier_cfg = tiers[tier_name]
tier_effort = str(tier_cfg.get("effort") or "")
candidates = list(tier_cfg.get("candidates") or [])
if not candidates:
    print(f"ERROR: Tier '{tier_name}' has no candidates in {cfg_path}.", file=sys.stderr)
    sys.exit(2)

if provider_order:
    order_map = {p: i for i, p in enumerate(provider_order)}
    def _prov_rank(item):
        slug = item if isinstance(item, str) else str(item.get("slug") or "")
        prov = slug.split("/", 1)[0].strip().lower() if "/" in slug else ""
        return order_map.get(prov, len(order_map))
    candidates.sort(key=_prov_rank)

fb_cfg = cfg.get("fallback") or {}
fb_enabled = fb_cfg.get("enabled", True) and not no_fb
abort_dirty = 1 if fb_cfg.get("abort_if_workspace_dirty", True) else 0

if not fb_enabled:
    candidates = candidates[:1]

print(f"META\x1f{tier_name}\x1f{abort_dirty}\x1f{profile_name}")
for c in candidates:
    if isinstance(c, str):
        slug, display, cand_effort = c, c, ""
    else:
        slug = str(c.get("slug") or "").strip()
        display = str(c.get("display") or slug).strip()
        cand_effort = str(c.get("effort") or "").strip()
    if not slug:
        continue
    eff = req_effort or cand_effort or tier_effort
    print(f"CAND\x1f{slug}\x1f{eff}\x1f{display}")
PYEOF
)"
  while IFS=$'\x1f' read -r kind col1 col2 col3; do
    if [[ "$kind" == "META" ]]; then
      RESOLVED_TIER="$col1"
      ABORT_IF_DIRTY="$col2"
      RESOLVED_PROFILE="$col3"
    elif [[ "$kind" == "CAND" ]]; then
      PLAN_LINES+=("${col1}"$'\x1f'"${col2}"$'\x1f'"${col3}")
    fi
  done <<< "$PLAN_RAW"
elif [[ "${#PLAN_LINES[@]}" -eq 0 ]]; then
  if [[ -n "$TIER" ]]; then
    echo "[CODEX-WORKER] Note: --tier '$TIER' requested, but no ~/.codex-worker/config.json found. Falling back to Codex default config." >&2
  fi
  PLAN_LINES+=(""$'\x1f'"${REASONING_EFFORT}"$'\x1f'"(default)")
fi

if [[ "${#PLAN_LINES[@]}" -eq 0 ]]; then
  echo "[CODEX-WORKER] No executable model candidates resolved." >&2
  exit 2
fi

git_snapshot() {
  if git -C "$WORK_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    {
      git -C "$WORK_DIR" status --porcelain 2>/dev/null || true
      echo "---DIFF---"
      git -C "$WORK_DIR" diff 2>/dev/null || true
    }
  fi
}

is_non_retryable_cli_error() {
  local log_file="$1"
  if grep -Eiq "unexpected argument|unrecognized option|unknown option|invalid value for|usage: codex" "$log_file" 2>/dev/null; then
    return 0
  fi
  return 1
}

TOTAL="${#PLAN_LINES[@]}"
ATTEMPT=0
LAST_EXIT=1
TMP_LOG="$(mktemp)"
trap 'rm -f "$TMP_LOG"' EXIT

echo "[CODEX-WORKER] Binary  : $CODEX_BIN"
echo "[CODEX-WORKER] WorkDir : $WORK_DIR"
echo "[CODEX-WORKER] Sandbox : $SANDBOX | ResumeLast: $RESUME_LAST | SessionId: ${RESUME_TARGET_ID:-(new)} | Tier: ${RESOLVED_TIER:-(none)} | Profile: ${RESOLVED_PROFILE:-(default)} | Candidates: $TOTAL"
if [[ -n "$RESOLVED_CONFIG" ]]; then
  echo "[CODEX-WORKER] Config  : $RESOLVED_CONFIG"
fi
echo "[CODEX-WORKER] Spec    : $SPEC_FILE"
echo "[CODEX-WORKER] Summary : $SUMMARY_FILE"

for line in "${PLAN_LINES[@]}"; do
  ATTEMPT=$((ATTEMPT + 1))
  IFS=$'\x1f' read -r CAND_MODEL CAND_EFFORT CAND_DISPLAY <<< "$line"

  rm -f "$SUMMARY_FILE"
  : > "$TMP_LOG"

  PRE_SNAPSHOT="$(git_snapshot)"

  ARGS=("exec" "--cd" "$WORK_DIR" "--sandbox" "$SANDBOX" "--color" "never")
  if [[ -n "$RESUME_TARGET_ID" ]]; then
    ARGS+=("resume" "$RESUME_TARGET_ID")
  elif [[ "$RESUME_LAST" -eq 1 ]]; then
    ARGS+=("resume" "--last")
  fi
  if [[ "$SKIP_GIT_CHECK" -eq 1 ]]; then
    ARGS+=("--skip-git-repo-check")
  fi
  if [[ -n "$CAND_MODEL" ]]; then
    ARGS+=("--model" "$CAND_MODEL")
  fi
  if [[ -n "$CAND_EFFORT" ]]; then
    ARGS+=("-c" "model_reasoning_effort=\"$CAND_EFFORT\"")
  fi
  for img in "${IMAGES[@]}"; do
    ARGS+=("--image" "$img")
  done
  ARGS+=("--output-last-message" "$SUMMARY_FILE" "-")

  echo "------------------------------------------------------------"
  echo "[CODEX-WORKER] Attempt $ATTEMPT/$TOTAL | Model: ${CAND_MODEL:-(default)} (${CAND_DISPLAY}) | Effort: ${CAND_EFFORT:-(default)}"
  echo "------------------------------------------------------------"

  set +e
  (
    cd "$WORK_DIR"
    "$CODEX_BIN" "${ARGS[@]}" < "$SPEC_FILE"
  ) 2>&1 | tee "$TMP_LOG"
  LAST_EXIT="${PIPESTATUS[0]}"
  set -e

  if [[ "$LAST_EXIT" -eq 0 ]]; then
    echo "------------------------------------------------------------"
    if [[ ! -f "$SUMMARY_FILE" ]]; then
      echo "[CODEX-WORKER] Warning: Codex exited 0, but summary file was not created at: $SUMMARY_FILE" >&2
    else
      echo "[CODEX-WORKER] Completed successfully with ${CAND_MODEL:-(default)} (${CAND_EFFORT:-(default)}). Final summary saved to: $SUMMARY_FILE"
    fi
    # Record last successful run (including session_id) for --resume-last precision
    if command -v python3 >/dev/null 2>&1; then
      mkdir -p "$(dirname "$LAST_RUN_FILE")"
      python3 - "$LAST_RUN_FILE" "$RESOLVED_TIER" "$CAND_MODEL" "$CAND_DISPLAY" "$CAND_EFFORT" "$SANDBOX" "$TMP_LOG" "$RESUME_TARGET_ID" << 'PYEOF'
import datetime, json, re, sys
path, tier, slug, display, effort, sandbox, log_path, fallback_sid = sys.argv[1:9]
session_id = fallback_sid.strip()
try:
    with open(log_path, encoding="utf-8", errors="ignore") as lf:
        for line in lf:
            m = re.match(r"^\s*session id:\s*([0-9a-fA-F-]+)\s*$", line)
            if m:
                session_id = m.group(1)
                break
except Exception:
    pass
data = {
    "tier": tier,
    "slug": slug,
    "display": display,
    "effort": effort,
    "sandbox": sandbox,
    "session_id": session_id,
    "timestamp": datetime.datetime.now(datetime.timezone.utc).isoformat(),
}
with open(path, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
PYEOF
    fi
    exit 0
  fi

  # Non-zero exit handling
  POST_SNAPSHOT="$(git_snapshot)"
  if [[ "$ABORT_IF_DIRTY" -eq 1 && "$PRE_SNAPSHOT" != "$POST_SNAPSHOT" ]]; then
    echo "------------------------------------------------------------" >&2
    echo "[CODEX-WORKER] Candidate '${CAND_MODEL:-(default)}' failed (exit $LAST_EXIT) AFTER modifying workspace files." >&2
    echo "[CODEX-WORKER] Aborting fallback to prevent partial-edit corruption. Inspect 'git status' and 'git diff'." >&2
    exit "$LAST_EXIT"
  fi

  if is_non_retryable_cli_error "$TMP_LOG"; then
    echo "------------------------------------------------------------" >&2
    echo "[CODEX-WORKER] Non-retryable CLI usage error detected (exit $LAST_EXIT). Aborting fallback." >&2
    exit "$LAST_EXIT"
  fi

  if [[ "$ATTEMPT" -lt "$TOTAL" ]]; then
    echo "[CODEX-WORKER] Candidate '${CAND_MODEL:-(default)}' failed (exit $LAST_EXIT, workspace clean). Switching to next fallback candidate..." >&2
  fi
done

echo "------------------------------------------------------------" >&2
echo "[CODEX-WORKER] All $TOTAL candidate(s) failed. Last exit code: $LAST_EXIT" >&2
exit "$LAST_EXIT"
