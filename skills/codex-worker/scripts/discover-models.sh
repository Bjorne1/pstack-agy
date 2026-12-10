#!/usr/bin/env bash
set -euo pipefail

JSON_OUTPUT=0
CODEX_HOME_OVERRIDE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --json)       JSON_OUTPUT=1; shift ;;
    --codex-home) CODEX_HOME_OVERRIDE="$2"; shift 2 ;;
    -h|--help)
      echo "Usage: discover-models.sh [--json] [--codex-home <dir>]"
      exit 0
      ;;
    *)
      echo "[CODEX-WORKER] Unknown option: $1" >&2
      exit 2
      ;;
  esac
done

if ! command -v python3 >/dev/null 2>&1; then
  echo "[CODEX-WORKER] python3 is required by discover-models.sh." >&2
  exit 127
fi

python3 - "$JSON_OUTPUT" "$CODEX_HOME_OVERRIDE" << 'PYEOF'
import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

json_output = sys.argv[1] == "1"
codex_home_arg = sys.argv[2]

codex_home = Path(
    codex_home_arg or os.environ.get("CODEX_HOME") or os.path.expanduser("~/.codex")
).expanduser()
config_toml_path = codex_home / "config.toml"


def strip_toml_value(raw: str) -> str:
    raw = raw.strip()
    if len(raw) >= 2 and raw[0] == raw[-1] and raw[0] in ('"', "'"):
        return raw[1:-1]
    return raw.split("#", 1)[0].strip().strip('"').strip("'")


def parse_config_toml(path: Path) -> dict:
    info = {
        "model": "",
        "model_provider": "",
        "model_reasoning_effort": "",
        "model_catalog_json": "",
        "model_catalog_url": "",
    }
    if not path.is_file():
        return info
    current_section = ""
    try:
        lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    except OSError:
        return info

    for line in lines:
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            current_section = stripped[1:-1].strip()
            continue
        m = re.match(r"^([A-Za-z0-9_.-]+)\s*=\s*(.+)$", stripped)
        if not m:
            continue
        key, val = m.group(1), strip_toml_value(m.group(2))
        if current_section == "" and key in info:
            info[key] = val
        elif key == "model_catalog_url" and not info["model_catalog_url"]:
            info["model_catalog_url"] = val
    return info


def resolve_wsl_or_posix_path(raw_path: str, base_dir: Path) -> Path:
    # Handle Windows paths inside WSL (e.g., C:/Users/... or C:\Users\...)
    if re.match(r"^[A-Za-z]:[/\\]", raw_path):
        try:
            converted = subprocess.check_output(
                ["wslpath", "-u", raw_path], stderr=subprocess.DEVNULL, text=True
            ).strip()
            if converted:
                return Path(converted)
        except (OSError, subprocess.CalledProcessError):
            drive = raw_path[0].lower()
            rest = raw_path[2:].replace("\\", "/").lstrip("/")
            return Path(f"/mnt/{drive}/{rest}")
    p = Path(raw_path).expanduser()
    if not p.is_absolute():
        p = base_dir / p
    return p


def load_catalog(cfg: dict) -> tuple[list, str, list]:
    checked = []
    candidates = []
    if cfg.get("model_catalog_json"):
        candidates.append(resolve_wsl_or_posix_path(cfg["model_catalog_json"], codex_home))
    for fallback_name in ("magpie-models.json", "magpie-desktop-models.json"):
        p = codex_home / fallback_name
        if p not in candidates:
            candidates.append(p)

    for path in candidates:
        checked.append(str(path))
        if path.is_file():
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
                models = data.get("models", data) if isinstance(data, dict) else data
                if isinstance(models, list) and models:
                    return models, str(path), checked
            except (OSError, json.JSONDecodeError):
                pass

    catalog_url = cfg.get("model_catalog_url", "")
    if catalog_url:
        checked.append(catalog_url)
        try:
            req = urllib.request.Request(catalog_url, headers={"Accept": "application/json"})
            with urllib.request.urlopen(req, timeout=5) as resp:
                data = json.loads(resp.read().decode("utf-8", errors="replace"))
                models = data.get("models", data) if isinstance(data, dict) else data
                if isinstance(models, list) and models:
                    return models, catalog_url, checked
        except Exception:
            pass

    return [], "", checked


def extract_provider_and_family(slug: str, display_name: str) -> tuple[str, str]:
    provider = "default"
    family = slug
    if "/" in slug:
        provider, family = slug.split("/", 1)
    elif "·" in display_name:
        parts = [p.strip() for p in display_name.split("·")]
        if len(parts) >= 2:
            family = parts[0]
            provider = parts[-1]
    return provider.strip(), family.strip()


def normalize_efforts(entry: dict) -> list[str]:
    efforts = []
    raw_levels = entry.get("supported_reasoning_levels") or entry.get("reasoning_levels") or []
    for item in raw_levels:
        if isinstance(item, str) and item not in efforts:
            efforts.append(item)
        elif isinstance(item, dict):
            eff = item.get("effort") or item.get("level")
            if isinstance(eff, str) and eff not in efforts:
                efforts.append(eff)
    return efforts


cfg = parse_config_toml(config_toml_path)
raw_models, source, checked_paths = load_catalog(cfg)

parsed_models = []
seen_slugs = set()
for entry in raw_models:
    if not isinstance(entry, dict):
        continue
    visibility = str(entry.get("visibility", "list")).lower()
    if visibility == "hide":
        continue
    slug = str(entry.get("slug") or entry.get("id") or "").strip()
    if not slug or slug in seen_slugs:
        continue
    seen_slugs.add(slug)
    display_name = str(entry.get("display_name") or entry.get("name") or slug).strip()
    provider, family = extract_provider_and_family(slug, display_name)
    efforts = normalize_efforts(entry)
    parsed_models.append({
        "slug": slug,
        "display_name": display_name,
        "provider": provider,
        "model_family": family,
        "supported_reasoning_levels": efforts,
        "default_reasoning_level": entry.get("default_reasoning_level", ""),
    })

providers = sorted({m["provider"] for m in parsed_models})
families = {}
for m in parsed_models:
    families.setdefault(m["model_family"], []).append(m["slug"])

result = {
    "codex_home": str(codex_home),
    "config_toml": str(config_toml_path),
    "config_defaults": {
        "model": cfg.get("model", ""),
        "model_provider": cfg.get("model_provider", ""),
        "model_reasoning_effort": cfg.get("model_reasoning_effort", ""),
    },
    "catalog_source": source,
    "checked_sources": checked_paths,
    "providers": providers,
    "families": families,
    "models": parsed_models,
}

if json_output:
    print(json.dumps(result, ensure_ascii=False, indent=2))
    sys.exit(0)

print(f"[CODEX-WORKER] Codex Home     : {result['codex_home']}")
print(f"[CODEX-WORKER] Catalog Source : {source or '(not found)'}")
if not parsed_models:
    print("[CODEX-WORKER] No visible models discovered.")
    print(f"[CODEX-WORKER] Checked        : {', '.join(checked_paths)}")
    sys.exit(1)

print(f"[CODEX-WORKER] Discovered {len(parsed_models)} visible model(s) across {len(providers)} provider(s): {', '.join(providers)}")
print("-" * 72)
for fam, slugs in sorted(families.items()):
    print(f"Family: {fam}")
    for m in parsed_models:
        if m["model_family"] == fam:
            eff_str = ",".join(m["supported_reasoning_levels"]) or "(unspecified)"
            print(f"  - {m['slug']}  |  {m['display_name']}  |  efforts: {eff_str}")
PYEOF
