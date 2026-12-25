[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$SpecFile,

    [Parameter(Mandatory = $true)]
    [string]$SummaryFile,

    [string]$WorkDir = (Get-Location).Path,

    [ValidateSet("read-only", "workspace-write", "danger-full-access")]
    [string]$Sandbox = "workspace-write",

    [string]$Model = "",

    [ValidateSet("", "minimal", "low", "medium", "high", "xhigh", "max", "ultra")]
    [string]$ReasoningEffort = "",

    [string]$Tier = "",

    [string]$Profile = "",

    [string]$ConfigFile = "",

    [switch]$NoFallback,

    [switch]$ResumeLast,

    [string]$SessionId = "",

    [switch]$SkipGitCheck,

    [string[]]$Image = @()
)

$ErrorActionPreference = "Stop"

# Ensure clean UTF-8 (no BOM) for both stdin piping to native binaries and console output
$utf8NoBom = [System.Text.UTF8Encoding]::new($false)
$OutputEncoding = $utf8NoBom
[Console]::InputEncoding  = $utf8NoBom
[Console]::OutputEncoding = $utf8NoBom

# 1. Resolve Codex CLI executable
$codexExe = $null
$cmd = Get-Command codex -ErrorAction SilentlyContinue
if ($cmd) {
    $codexExe = $cmd.Source
}
if (-not $codexExe) {
    $candidates = @(
        (Join-Path $env:LOCALAPPDATA "Programs\OpenAI\Codex\bin\codex.exe"),
        (Join-Path $HOME ".codex\packages\standalone\current\bin\codex.exe"),
        (Join-Path $env:APPDATA "npm\codex.cmd")
    )
    foreach ($candidate in $candidates) {
        if ($candidate -and (Test-Path -LiteralPath $candidate)) {
            $codexExe = $candidate
            break
        }
    }
}
if (-not $codexExe) {
    Write-Error "[CODEX-WORKER] Could not locate codex executable. Ensure OpenAI Codex CLI is installed."
    exit 127
}

# 2. Validate paths and ensure output directory exists
$WorkDir     = [System.IO.Path]::GetFullPath($WorkDir)
$SpecFile    = [System.IO.Path]::GetFullPath($SpecFile)
$SummaryFile = [System.IO.Path]::GetFullPath($SummaryFile)

if (-not (Test-Path -LiteralPath $WorkDir -PathType Container)) {
    Write-Error "[CODEX-WORKER] WorkDir does not exist: $WorkDir"
    exit 2
}
if (-not (Test-Path -LiteralPath $SpecFile -PathType Leaf)) {
    Write-Error "[CODEX-WORKER] SpecFile does not exist: $SpecFile"
    exit 2
}

$summaryDir = Split-Path -Parent $SummaryFile
if ($summaryDir -and -not (Test-Path -LiteralPath $summaryDir)) {
    New-Item -ItemType Directory -Path $summaryDir -Force | Out-Null
}

# 3. Auto-register .codex-tasks/ in local .git/info/exclude so task files never dirty git status
$gitDir = Join-Path $WorkDir ".git"
if (Test-Path -LiteralPath $gitDir -PathType Container) {
    $excludeFile = Join-Path $gitDir "info\exclude"
    if (Test-Path -LiteralPath $excludeFile -PathType Leaf) {
        $existing = Get-Content -LiteralPath $excludeFile -Encoding UTF8 -ErrorAction SilentlyContinue
        if ($existing -notcontains ".codex-tasks/") {
            Add-Content -LiteralPath $excludeFile -Value "`n# Antigravity codex-worker task artifacts`n.codex-tasks/" -Encoding UTF8
        }
    }
}

# 4. Resolve config file (explicit > project-local > global)
$resolvedConfig = ""
if ($ConfigFile -ne "") {
    if (-not (Test-Path -LiteralPath $ConfigFile -PathType Leaf)) {
        Write-Error "[CODEX-WORKER] Specified -ConfigFile not found: $ConfigFile"
        exit 2
    }
    $resolvedConfig = [System.IO.Path]::GetFullPath($ConfigFile)
} elseif (Test-Path -LiteralPath (Join-Path $WorkDir ".codex-tasks\config.json") -PathType Leaf) {
    $resolvedConfig = Join-Path $WorkDir ".codex-tasks\config.json"
} elseif (Test-Path -LiteralPath (Join-Path $HOME ".codex-worker\config.json") -PathType Leaf) {
    $resolvedConfig = Join-Path $HOME ".codex-worker\config.json"
}

$lastRunFile = Join-Path $WorkDir ".codex-tasks\.last-run.json"
$plan = @()
$abortIfDirty = $true
$resolvedTier = $Tier
$resolvedProfile = $Profile
$resumeTargetId = $SessionId.Trim()

if ($ResumeLast -and $resumeTargetId -eq "" -and (Test-Path -LiteralPath $lastRunFile -PathType Leaf)) {
    try {
        $lrTmp = Get-Content -LiteralPath $lastRunFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($lrTmp.PSObject.Properties.Name -contains "session_id" -and $lrTmp.session_id) {
            $resumeTargetId = "$($lrTmp.session_id)".Trim()
        }
    } catch {}
}

if ($Model -ne "") {
    $plan += [PSCustomObject]@{ slug = $Model; effort = $ReasoningEffort; display = $Model }
} elseif (($ResumeLast -or $SessionId -ne "") -and (Test-Path -LiteralPath $lastRunFile -PathType Leaf)) {
    try {
        $lr = Get-Content -LiteralPath $lastRunFile -Raw -Encoding UTF8 | ConvertFrom-Json
        $savedSid = if ($lr.PSObject.Properties.Name -contains "session_id" -and $lr.session_id) { "$($lr.session_id)".Trim() } else { "" }
        if ($SessionId -eq "" -or $savedSid -eq "" -or $SessionId.Trim() -eq $savedSid) {
            $eff = if ($ReasoningEffort -ne "") { $ReasoningEffort } else { "$($lr.effort)" }
            $plan += [PSCustomObject]@{ slug = "$($lr.slug)"; effort = $eff; display = if ($lr.display) { "$($lr.display)" } else { "$($lr.slug)" } }
        }
    } catch {
        if ($ResumeLast) {
            $plan += [PSCustomObject]@{ slug = ""; effort = $ReasoningEffort; display = "(default)" }
        }
    }
}

if ($plan.Count -eq 0 -and $resolvedConfig -ne "") {
    $cfg = Get-Content -LiteralPath $resolvedConfig -Raw -Encoding UTF8 | ConvertFrom-Json
    $tiersObj = $cfg.tiers
    $profileName = if ($Profile -ne "") { $Profile.Trim() } elseif ($cfg.PSObject.Properties.Name -contains "active_profile" -and $cfg.active_profile) { "$($cfg.active_profile)".Trim() } else { "" }
    $providerOrder = @()
    if ($profileName -ne "") {
        $profProp = if ($cfg.PSObject.Properties.Name -contains "profiles" -and $cfg.profiles) { $cfg.profiles.PSObject.Properties[$profileName] } else { $null }
        if (-not $profProp) {
            Write-Error "[CODEX-WORKER] Profile '$profileName' not found in $resolvedConfig."
            exit 2
        }
        $resolvedProfile = $profileName
        $profVal = $profProp.Value
        if ($profVal -is [System.Collections.IEnumerable] -and -not ($profVal -is [string]) -and -not ($profVal -is [PSCustomObject])) {
            $providerOrder = @($profVal | ForEach-Object { "$_".Trim().ToLower() } | Where-Object { $_ -ne "" })
        } elseif ($profVal -is [PSCustomObject]) {
            if ($profVal.PSObject.Properties.Name -contains "tiers" -and $profVal.tiers) {
                $tiersObj = $profVal.tiers
            } elseif ($profVal.PSObject.Properties.Name -contains "providers" -and $profVal.providers) {
                $providerOrder = @($profVal.providers | ForEach-Object { "$_".Trim().ToLower() } | Where-Object { $_ -ne "" })
            }
        }
    }

    $tierName = if ($Tier -ne "") { $Tier } elseif ($cfg.default_tier) { "$($cfg.default_tier)" } else { "medium" }
    $tierProp = $tiersObj.PSObject.Properties[$tierName]
    if (-not $tierProp) {
        Write-Error "[CODEX-WORKER] Tier '$tierName' not found in $resolvedConfig."
        exit 2
    }
    $resolvedTier = $tierName
    $tierCfg = $tierProp.Value
    $tierEffort = if ($tierCfg.effort) { "$($tierCfg.effort)" } else { "" }
    $fbEnabled = $true
    if ($cfg.PSObject.Properties.Name -contains "fallback" -and $cfg.fallback) {
        if ($cfg.fallback.PSObject.Properties.Name -contains "enabled") { $fbEnabled = [bool]$cfg.fallback.enabled }
        if ($cfg.fallback.PSObject.Properties.Name -contains "abort_if_workspace_dirty") { $abortIfDirty = [bool]$cfg.fallback.abort_if_workspace_dirty }
    }
    if ($NoFallback) { $fbEnabled = $false }

    $candList = @($tierCfg.candidates)
    if ($candList.Count -eq 0) {
        Write-Error "[CODEX-WORKER] Tier '$tierName' has no candidates in $resolvedConfig."
        exit 2
    }
    if ($providerOrder.Count -gt 0) {
        $indexed = for ($i = 0; $i -lt $candList.Count; $i++) {
            $item = $candList[$i]
            $s = if ($item -is [string]) { $item } else { "$($item.slug)" }
            $prov = if ($s -match "/") { ($s -split "/", 2)[0].Trim().ToLower() } else { "" }
            $rank = $providerOrder.IndexOf($prov)
            if ($rank -lt 0) { $rank = $providerOrder.Count }
            [PSCustomObject]@{ Rank = $rank; Idx = $i; Item = $item }
        }
        $candList = @($indexed | Sort-Object Rank, Idx | ForEach-Object { $_.Item })
    }
    if (-not $fbEnabled) { $candList = @($candList[0]) }

    foreach ($c in $candList) {
        if ($c -is [string]) {
            $slug = $c.Trim(); $disp = $slug; $cEff = ""
        } else {
            $slug = "$($c.slug)".Trim()
            $disp = if ($c.display) { "$($c.display)".Trim() } else { $slug }
            $cEff = if ($c.PSObject.Properties.Name -contains "effort" -and $c.effort) { "$($c.effort)".Trim() } else { "" }
        }
        if (-not $slug) { continue }
        $eff = if ($ReasoningEffort -ne "") { $ReasoningEffort } elseif ($cEff -ne "") { $cEff } else { $tierEffort }
        $plan += [PSCustomObject]@{ slug = $slug; effort = $eff; display = $disp }
    }
} elseif ($plan.Count -eq 0) {
    if ($Tier -ne "") {
        Write-Warning "[CODEX-WORKER] -Tier '$Tier' requested, but no ~/.codex-worker/config.json found. Falling back to Codex default config."
    }
    $plan += [PSCustomObject]@{ slug = ""; effort = $ReasoningEffort; display = "(default)" }
}

$specContent = Get-Content -LiteralPath $SpecFile -Raw -Encoding UTF8
if ([string]::IsNullOrWhiteSpace($specContent)) {
    Write-Error "[CODEX-WORKER] SpecFile is empty: $SpecFile"
    exit 2
}

function Get-GitSnapshot([string]$dir) {
    try {
        $inside = & git -C $dir rev-parse --is-inside-work-tree 2>$null
        if ($LASTEXITCODE -eq 0 -and $inside -eq "true") {
            $st = (& git -C $dir status --porcelain 2>$null) -join "`n"
            $df = (& git -C $dir diff 2>$null) -join "`n"
            return "$st`n---DIFF---`n$df"
        }
    } catch {}
    return ""
}

$total = $plan.Count
$attempt = 0
$lastExit = 1

Write-Host "[CODEX-WORKER] Binary  : $codexExe"
Write-Host "[CODEX-WORKER] WorkDir : $WorkDir"
Write-Host "[CODEX-WORKER] Sandbox : $Sandbox | ResumeLast: $ResumeLast | SessionId: $(if ($resumeTargetId) { $resumeTargetId } else { '(new)' }) | Tier: $(if ($resolvedTier) { $resolvedTier } else { '(none)' }) | Profile: $(if ($resolvedProfile) { $resolvedProfile } else { '(default)' }) | Candidates: $total"
if ($resolvedConfig) { Write-Host "[CODEX-WORKER] Config  : $resolvedConfig" }
Write-Host "[CODEX-WORKER] Spec    : $SpecFile"
Write-Host "[CODEX-WORKER] Summary : $SummaryFile"

foreach ($cand in $plan) {
    $attempt++
    if (Test-Path -LiteralPath $SummaryFile) {
        Remove-Item -LiteralPath $SummaryFile -Force
    }
    $preSnapshot = Get-GitSnapshot $WorkDir

    $codexArgs = @("exec", "--cd", $WorkDir, "--sandbox", $Sandbox, "--color", "never")
    if ($resumeTargetId -ne "") { $codexArgs += @("resume", $resumeTargetId) }
    elseif ($ResumeLast) { $codexArgs += @("resume", "--last") }
    if ($SkipGitCheck) { $codexArgs += "--skip-git-repo-check" }
    if ($cand.slug -ne "") { $codexArgs += @("--model", $cand.slug) }
    if ($cand.effort -ne "") { $codexArgs += @("-c", "model_reasoning_effort=`"$($cand.effort)`"") }
    foreach ($img in $Image) {
        if ($img) { $codexArgs += @("--image", ([System.IO.Path]::GetFullPath($img))) }
    }
    $codexArgs += @("--output-last-message", $SummaryFile, "-")

    Write-Host "------------------------------------------------------------"
    Write-Host "[CODEX-WORKER] Attempt $attempt/$total | Model: $(if ($cand.slug) { $cand.slug } else { '(default)' }) ($($cand.display)) | Effort: $(if ($cand.effort) { $cand.effort } else { '(default)' })"
    Write-Host "------------------------------------------------------------"

    $capturedLines = @()
    Push-Location -LiteralPath $WorkDir
    try {
        $ErrorActionPreference = "Continue"
        $specContent | & $codexExe @codexArgs 2>&1 | ForEach-Object {
            $lineStr = "$_"
            $capturedLines += $lineStr
            Write-Host $lineStr
        }
        $lastExit = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = "Stop"
        Pop-Location
    }

    if ($lastExit -eq 0) {
        Write-Host "------------------------------------------------------------"
        if (-not (Test-Path -LiteralPath $SummaryFile -PathType Leaf)) {
            Write-Warning "[CODEX-WORKER] Codex exited 0, but SummaryFile was not created at: $SummaryFile"
        } else {
            Write-Host "[CODEX-WORKER] Completed successfully with $(if ($cand.slug) { $cand.slug } else { '(default)' }). Final summary saved to: $SummaryFile"
        }
        $capturedSessionId = $resumeTargetId
        foreach ($ln in $capturedLines) {
            if ($ln -match '^\s*session id:\s*([0-9a-fA-F-]+)\s*$') {
                $capturedSessionId = $Matches[1]
                break
            }
        }
        $lrDir = Split-Path -Parent $lastRunFile
        if ($lrDir -and -not (Test-Path -LiteralPath $lrDir)) { New-Item -ItemType Directory -Path $lrDir -Force | Out-Null }
        [PSCustomObject]@{
            tier = $resolvedTier
            slug = $cand.slug
            display = $cand.display
            effort = $cand.effort
            sandbox = $Sandbox
            session_id = $capturedSessionId
            timestamp = (Get-Date).ToUniversalTime().ToString("o")
        } | ConvertTo-Json | Set-Content -LiteralPath $lastRunFile -Encoding UTF8
        exit 0
    }

    $postSnapshot = Get-GitSnapshot $WorkDir
    if ($abortIfDirty -and ($preSnapshot -ne $postSnapshot)) {
        Write-Error "[CODEX-WORKER] Candidate '$($cand.slug)' failed (exit $lastExit) AFTER modifying workspace files. Aborting fallback to prevent partial-edit corruption."
        exit $lastExit
    }

    $joinedLog = $capturedLines -join "`n"
    if ($joinedLog -match 'unexpected argument|unrecognized option|unknown option|invalid value for|usage: codex') {
        Write-Error "[CODEX-WORKER] Non-retryable CLI usage error detected (exit $lastExit). Aborting fallback."
        exit $lastExit
    }

    if ($attempt -lt $total) {
        Write-Warning "[CODEX-WORKER] Candidate '$($cand.slug)' failed (exit $lastExit, workspace clean). Switching to next fallback candidate..."
    }
}

Write-Error "[CODEX-WORKER] All $total candidate(s) failed. Last exit code: $lastExit"
exit $lastExit
