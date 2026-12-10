[CmdletBinding()]
param(
    [switch]$Json,
    [string]$CodexHome = ""
)

$ErrorActionPreference = "Stop"
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom

if (-not $CodexHome) {
    $CodexHome = if ($env:CODEX_HOME) { $env:CODEX_HOME } else { Join-Path $HOME ".codex" }
}
$configTomlPath = Join-Path $CodexHome "config.toml"

function Strip-TomlValue([string]$raw) {
    $v = $raw.Trim()
    if ($v.Length -ge 2 -and (($v.StartsWith('"') -and $v.EndsWith('"')) -or ($v.StartsWith("'") -and $v.EndsWith("'")))) {
        return $v.Substring(1, $v.Length - 2)
    }
    $hashIdx = $v.IndexOf('#')
    if ($hashIdx -ge 0) { $v = $v.Substring(0, $hashIdx) }
    return $v.Trim().Trim('"').Trim("'")
}

$cfg = @{
    model = ""
    model_provider = ""
    model_reasoning_effort = ""
    model_catalog_json = ""
    model_catalog_url = ""
}

if (Test-Path -LiteralPath $configTomlPath -PathType Leaf) {
    $section = ""
    foreach ($line in (Get-Content -LiteralPath $configTomlPath -Encoding UTF8)) {
        $s = $line.Trim()
        if (-not $s -or $s.StartsWith("#")) { continue }
        if ($s.StartsWith("[") -and $s.EndsWith("]")) {
            $section = $s.Substring(1, $s.Length - 2).Trim()
            continue
        }
        if ($s -match '^([A-Za-z0-9_.-]+)\s*=\s*(.+)$') {
            $k = $Matches[1]
            $v = Strip-TomlValue $Matches[2]
            if ($section -eq "" -and $cfg.ContainsKey($k)) {
                $cfg[$k] = $v
            } elseif ($k -eq "model_catalog_url" -and -not $cfg.model_catalog_url) {
                $cfg.model_catalog_url = $v
            }
        }
    }
}

$checked = @()
$candidates = @()
if ($cfg.model_catalog_json) {
    $p = $cfg.model_catalog_json
    if (-not [System.IO.Path]::IsPathRooted($p)) {
        $p = Join-Path $CodexHome $p
    }
    $candidates += $p
}
foreach ($fallback in @("magpie-models.json", "magpie-desktop-models.json")) {
    $fp = Join-Path $CodexHome $fallback
    if ($candidates -notcontains $fp) { $candidates += $fp }
}

$rawModels = @()
$catalogSource = ""
foreach ($c in $candidates) {
    $checked += $c
    if (Test-Path -LiteralPath $c -PathType Leaf) {
        try {
            $parsed = Get-Content -LiteralPath $c -Raw -Encoding UTF8 | ConvertFrom-Json
            $list = if ($parsed.PSObject.Properties.Name -contains "models") { $parsed.models } else { $parsed }
            if ($list -and @($list).Count -gt 0) {
                $rawModels = @($list)
                $catalogSource = $c
                break
            }
        } catch {}
    }
}

if ($rawModels.Count -eq 0 -and $cfg.model_catalog_url) {
    $checked += $cfg.model_catalog_url
    try {
        $resp = Invoke-RestMethod -Uri $cfg.model_catalog_url -TimeoutSec 5
        $list = if ($resp.PSObject.Properties.Name -contains "models") { $resp.models } else { $resp }
        if ($list -and @($list).Count -gt 0) {
            $rawModels = @($list)
            $catalogSource = $cfg.model_catalog_url
        }
    } catch {}
}

$models = @()
$seen = @{}
foreach ($entry in $rawModels) {
    if (-not $entry) { continue }
    $vis = if ($entry.PSObject.Properties.Name -contains "visibility") { "$($entry.visibility)".ToLower() } else { "list" }
    if ($vis -eq "hide") { continue }
    $slug = if ($entry.PSObject.Properties.Name -contains "slug" -and $entry.slug) { "$($entry.slug)".Trim() }
            elseif ($entry.PSObject.Properties.Name -contains "id" -and $entry.id) { "$($entry.id)".Trim() }
            else { "" }
    if (-not $slug -or $seen.ContainsKey($slug)) { continue }
    $seen[$slug] = $true

    $display = if ($entry.PSObject.Properties.Name -contains "display_name" -and $entry.display_name) { "$($entry.display_name)".Trim() }
               elseif ($entry.PSObject.Properties.Name -contains "name" -and $entry.name) { "$($entry.name)".Trim() }
               else { $slug }

    $provider = "default"
    $family = $slug
    if ($slug.Contains("/")) {
        $parts = $slug.Split("/", 2)
        $provider = $parts[0].Trim()
        $family = $parts[1].Trim()
    } elseif ($display.Contains([char]0x00B7)) {
        $parts = $display.Split([char]0x00B7)
        if ($parts.Count -ge 2) {
            $family = $parts[0].Trim()
            $provider = $parts[$parts.Count - 1].Trim()
        }
    }

    $efforts = @()
    $rawLevels = if ($entry.PSObject.Properties.Name -contains "supported_reasoning_levels") { $entry.supported_reasoning_levels }
                 elseif ($entry.PSObject.Properties.Name -contains "reasoning_levels") { $entry.reasoning_levels }
                 else { @() }
    foreach ($lvl in @($rawLevels)) {
        if ($lvl -is [string] -and $efforts -notcontains $lvl) {
            $efforts += $lvl
        } elseif ($lvl -and $lvl.PSObject.Properties.Name -contains "effort" -and $efforts -notcontains "$($lvl.effort)") {
            $efforts += "$($lvl.effort)"
        }
    }

    $models += [PSCustomObject]@{
        slug = $slug
        display_name = $display
        provider = $provider
        model_family = $family
        supported_reasoning_levels = $efforts
        default_reasoning_level = if ($entry.PSObject.Properties.Name -contains "default_reasoning_level") { "$($entry.default_reasoning_level)" } else { "" }
    }
}

$providers = @($models | ForEach-Object { $_.provider } | Sort-Object -Unique)
$families = @{}
foreach ($m in $models) {
    if (-not $families.ContainsKey($m.model_family)) { $families[$m.model_family] = @() }
    $families[$m.model_family] += $m.slug
}

$result = [PSCustomObject]@{
    codex_home = $CodexHome
    config_toml = $configTomlPath
    config_defaults = [PSCustomObject]@{
        model = $cfg.model
        model_provider = $cfg.model_provider
        model_reasoning_effort = $cfg.model_reasoning_effort
    }
    catalog_source = $catalogSource
    checked_sources = $checked
    providers = $providers
    families = $families
    models = $models
}

if ($Json) {
    $result | ConvertTo-Json -Depth 6
    exit 0
}

Write-Host "[CODEX-WORKER] Codex Home     : $CodexHome"
Write-Host "[CODEX-WORKER] Catalog Source : $(if ($catalogSource) { $catalogSource } else { '(not found)' })"
if ($models.Count -eq 0) {
    Write-Host "[CODEX-WORKER] No visible models discovered."
    Write-Host "[CODEX-WORKER] Checked        : $($checked -join ', ')"
    exit 1
}

Write-Host "[CODEX-WORKER] Discovered $($models.Count) visible model(s) across $($providers.Count) provider(s): $($providers -join ', ')"
Write-Host ("-" * 72)
foreach ($fam in ($families.Keys | Sort-Object)) {
    Write-Host "Family: $fam"
    foreach ($m in ($models | Where-Object { $_.model_family -eq $fam })) {
        $effStr = if ($m.supported_reasoning_levels.Count -gt 0) { $m.supported_reasoning_levels -join "," } else { "(unspecified)" }
        Write-Host "  - $($m.slug)  |  $($m.display_name)  |  efforts: $effStr"
    }
}
