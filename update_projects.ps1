param(
  # Folders to search for projects that use run-planner. Default: the folder holding this repository.
  [string[]]$Root = @((Split-Path $PSScriptRoot -Parent)),
  # Only show what would change. Changes nothing, the plugin included.
  [switch]$Check,
  # Also drop the previous generation's Sonnet and Opus ids from each runs/runner.json, so the
  # project follows the runner's defaults. Leave it out for a project kept on 5.5 on purpose.
  [switch]$NewModels,
  # Commit the updated files in each project (only these files, never pushed).
  [switch]$Commit,
  # Use this skill folder and leave the installed plugin alone (for example a local clone's).
  [string]$SkillDir = "",
  # How many folder levels below each root to search.
  [int]$Depth = 4
)

# run-planner: updates the installed plugin, then the runner in every project that uses it.
#
#   .\update_projects.ps1 -Check                      # what would change
#   .\update_projects.ps1 -NewModels -Commit          # update everything, move to the 5.6 models
#   .\update_projects.ps1 -Root C:\Work,D:\Projects
#
# A project is a folder with tools/run-planner/VERSION. One with a run in progress is skipped.

$ErrorActionPreference = "Stop"
$pluginId = "run-planner@run-planner-local"

function Get-Plugin {
  $json = (& claude plugin list --json) -join "`n" | ConvertFrom-Json
  return @($json) | ForEach-Object { $_ } | Where-Object { $_.id -eq $pluginId } | Select-Object -First 1
}

# 1. The plugin.
if (-not $SkillDir) {
  if (-not $Check) {
    & claude plugin marketplace update run-planner-local
    if ($LASTEXITCODE -ne 0) { Write-Host "The marketplace could not be refreshed; nothing was updated." -ForegroundColor Red; exit 1 }
    & claude plugin update $pluginId
    if ($LASTEXITCODE -ne 0) { Write-Host "The plugin could not be updated; no project was changed." -ForegroundColor Red; exit 1 }
  }
  $plugin = Get-Plugin
  if (-not $plugin) { Write-Host "$pluginId is not installed. Install it, or pass -SkillDir <folder of the plan-run skill>." -ForegroundColor Red; exit 1 }
  $SkillDir = Join-Path $plugin.installPath "skills\plan-run"
}
$SkillDir = (Resolve-Path $SkillDir).Path
$new = [version](Get-Content (Join-Path $SkillDir "VERSION.txt") -TotalCount 1).Trim()
$installer = [scriptblock]::Create((Get-Content -Raw (Join-Path $SkillDir "scripts\install.ps1.txt")))
Write-Host "run-planner $new ($SkillDir)" -ForegroundColor Cyan
if ($Check) { Write-Host "Check only: the plugin is not updated first, so this compares with the version installed now." -ForegroundColor DarkGray }

# An old copy in the user's skills folder is offered to Claude next to the plugin.
$copy = Join-Path $HOME ".claude\skills\run-planner\VERSION.txt"
if (Test-Path $copy) {
  $copyVersion = (Get-Content $copy -TotalCount 1).Trim()
  if ([version]$copyVersion -lt $new) { Write-Host "Note: $(Split-Path $copy) is a separate copy of the skill, version $copyVersion. Claude may plan with it instead of the plugin; delete it if you use the plugin." -ForegroundColor Yellow }
}

# 2. The projects.
function Find-Projects([string]$dir, [int]$left) {
  if (Test-Path -LiteralPath (Join-Path $dir "tools\run-planner\VERSION")) { $dir }
  if ($left -le 0) { return }
  foreach ($d in Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue) {
    # No dependency or hidden folders, and no links (they can loop).
    if ($d.Name -match "^(\.|node_modules$|venv$)" -or ($d.Attributes -band [IO.FileAttributes]::ReparsePoint)) { continue }
    Find-Projects $d.FullName ($left - 1)
  }
}
# The run in progress, if any: its state says running and its process is still a PowerShell.
function Get-ActiveRun([string]$project) {
  foreach ($f in Get-ChildItem -Path (Join-Path $project ".runlogs\*\state.json") -ErrorAction SilentlyContinue) {
    try { $s = Get-Content -LiteralPath $f.FullName -Raw | ConvertFrom-Json } catch { continue }
    if ($s.state -ne "running") { continue }
    $p = Get-Process -Id $s.pid -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -match "^(pwsh|powershell)$") { return $f.Directory.Name }
  }
}
# runner.json without the sonnet/opus 5.5 entries, or $null when it has none. Only the "models"
# block is rewritten, so the rest of the owner's file keeps its layout.
function Get-UnpinnedConfig([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return $null }
  $text = [IO.File]::ReadAllText($path)
  $models = ($text | ConvertFrom-Json).models
  if (-not $models) { return $null }
  $all = @($models.PSObject.Properties)
  $keep = @($all | Where-Object { -not ($_.Name -in @("sonnet", "opus") -and $_.Value -match "^claude-(sonnet|opus)-5-5$") })
  if ($keep.Count -eq $all.Count) { return $null }
  $keep = @($keep | Where-Object { -not ($_.Name -eq "haiku" -and $_.Value -eq "claude-haiku-5-5") })   # the default anyway
  $body = ($keep | ForEach-Object { "$(ConvertTo-Json $_.Name): $(ConvertTo-Json $_.Value)" }) -join ", "
  $block = if ($body) { "`"models`": { $body }" } else { "`"models`": {}" }
  return ([regex]'"models"\s*:\s*\{[^{}]*\}').Replace($text, $block.Replace('$', '$$'), 1)
}

$projects = @($Root | ForEach-Object { Find-Projects (Resolve-Path $_).Path $Depth } | Sort-Object -Unique)
$report = foreach ($p in $projects) {
  $row = [pscustomobject]@{ Project = $p; From = ""; To = ""; Models = ""; Result = "" }
  try {
    $row.From = (Get-Content -LiteralPath (Join-Path $p "tools\run-planner\VERSION") -TotalCount 1).Trim()
    $cfgPath = Join-Path $p "runs\runner.json"
    $unpinned = Get-UnpinnedConfig $cfgPath
    $row.Models = if (-not $unpinned) { "ok" } elseif ($NewModels) { "5.5 -> defaults" } else { "pinned to 5.5" }
    $active = Get-ActiveRun $p
    $install = [version]$row.From -lt $new
    $row.To = if ($install) { "$new" } else { $row.From }
    if ($active) { $row.To = $row.From; $row.Models = "unchanged"; $row.Result = "skipped: run $active is in progress" }
    elseif (-not $install -and -not ($unpinned -and $NewModels)) { $row.Result = "up to date" }
    elseif ($Check) { $row.Result = "would update" }
    else {
      $tracked = @("tools/run-planner", "runs/runner.json", "runs/PROJECT.md", "runs/browser-mcp.json", ".gitignore")
      # The owner's own uncommitted edits to these files must not end up in our commit.
      $dirty = $Commit -and [bool](& git -C $p status --porcelain -- @tracked)
      # Before the installer, so it does not report ids that are about to go.
      if ($unpinned -and $NewModels) { [IO.File]::WriteAllText($cfgPath, $unpinned, (New-Object Text.UTF8Encoding $false)) }
      if ($install) { & $installer -SkillDir $SkillDir -Project $p *> $null }
      $row.Result = "updated"
      if ($dirty) { $row.Result = "updated, NOT committed: these files had your own changes" }
      elseif ($Commit) {
        # Files the project ignores are left out; anything else already staged stays out of the commit.
        $ErrorActionPreference = "Continue"
        $paths = @($tracked |
          Where-Object { (Test-Path -LiteralPath (Join-Path $p $_)) -and $(& git -C $p check-ignore -q -- $_ 2>$null; $LASTEXITCODE -eq 1) })
        & git -C $p add -- @paths 2>$null
        & git -C $p diff --cached --quiet -- @paths 2>$null
        if ($LASTEXITCODE -eq 0) { $row.Result = "updated, nothing to commit" }
        else {
          & git -C $p commit -q -m "Update run-planner to $new" -- @paths 2>$null | Out-Null
          $row.Result = if ($LASTEXITCODE -eq 0) { "updated, committed" } else { "updated, NOT committed (git refused)" }
        }
        $ErrorActionPreference = "Stop"
      }
    }
  } catch { $ErrorActionPreference = "Stop"; $row.Result = "FAILED: $($_.Exception.Message)" }
  $row
}
if (-not $projects.Count) { Write-Host "No project with tools/run-planner under: $($Root -join ', ')" -ForegroundColor Yellow; exit 0 }
$report | Format-Table -AutoSize -Wrap | Out-String -Width 200 | Write-Host
if (@($report | Where-Object { $_.Models -eq "pinned to 5.5" }).Count) { Write-Host "Projects pinned to 5.5 stay on it. Add -NewModels to move them to the runner's defaults." -ForegroundColor Yellow }
if (@($report | Where-Object { $_.Result -like "FAILED*" }).Count) { exit 1 }
