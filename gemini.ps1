<#
.SYNOPSIS
    Force-enable Google Gemini (GLIC) in Chrome 150+ for non-US users.
.DESCRIPTION
    This script manipulates Chrome's Local State and Profile Preferences to:
    - Register GLIC experimental flags (chrome://flags)
    - Set locale / country to en-US
    - Mark first-run experience as completed
    - Create a desktop shortcut that disables country & locale filtering
    Works around Chrome's built-in country/locale gating for Gemini.
.NOTES
    Author: community project
    Repo:  https://github.com/<your-username>/gemini-chrome-enabler
    License: MIT
#>

#Requires -Version 5.1

param(
    [switch]$Help,
    [switch]$DryRun,
    [switch]$NoShortcut
)

if ($Help) {
    Get-Help $PSCommandPath -Full
    exit 0
}

# ── Paths ──────────────────────────────────────────────────────────
$chromeStatePath  = "$env:LOCALAPPDATA\Google\Chrome\User Data\Local State"
$chromePrefsPath   = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Preferences"
$desktopPath       = [Environment]::GetFolderPath("Desktop")
$chromeExePath    = "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe"
if (-not (Test-Path $chromeExePath)) {
    $chromeExePath = "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe"
    if (-not (Test-Path $chromeExePath)) {
        Write-Host "[FAIL] Chrome not found at standard paths." -ForegroundColor Red
        exit 1
    }
}

# ── Helper functions ───────────────────────────────────────────────
function Write-Step($msg) { Write-Host ">> $msg" -ForegroundColor Yellow }
function Write-OK($msg)   { Write-Host " [OK] $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host " [!!] $msg" -ForegroundColor Magenta }
function Write-Fail($msg) { Write-Host "[FAIL] $msg" -ForegroundColor Red; $script:errors++ }

# ── Banner ─────────────────────────────────────────────────────────
$banner = @"

  +------------------------------------------+
  |     Gemini in Chrome Enabler v2.0        |
  |     Chrome 150+  .  Windows              |
  +------------------------------------------+

"@
Write-Host $banner -ForegroundColor Cyan

# ── Check Chrome is closed ─────────────────────────────────────────
Write-Step "Checking Chrome processes..."
$chromeProcesses = Get-Process -Name "chrome" -ErrorAction SilentlyContinue
if ($chromeProcesses) {
    Write-Warn "Chrome is running -- please close it first."
    Read-Host "  Press Enter after closing Chrome..."
    Start-Sleep -Seconds 2
    $chromeProcesses = Get-Process -Name "chrome" -ErrorAction SilentlyContinue
    if ($chromeProcesses) {
        Write-Fail "Chrome is still running. Aborting."
        exit 1
    }
}
Write-OK "Chrome is closed."

# ── Dry-run guard ──────────────────────────────────────────────────
if ($DryRun) {
    Write-Host "[DRY-RUN] No files will be modified." -ForegroundColor Cyan
}

$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$script:errors = 0

# ===================================================================
# STEP 1 -- Local State
# ===================================================================
Write-Step "Step 1/3 -- Patching Local State..."

if (-not (Test-Path $chromeStatePath)) {
    Write-Fail "Local State not found: $chromeStatePath"
    exit 1
}

if (-not $DryRun) {
    Copy-Item -Path $chromeStatePath -Destination "$chromeStatePath.bak" -Force
    Write-OK "Backup saved -> Local State.bak"
}

$configText = [System.IO.File]::ReadAllText($chromeStatePath, [System.Text.Encoding]::UTF8)
$config = $configText | ConvertFrom-Json

# 1a. GLIC lab experiments
$glicFlags = @("glic@1","glic-actor@1","glic-daisy-chain-new-tabs@1",
               "glic-default-to-last-active-conversation@1","glic-pre-warming@1")

$existing = [System.Collections.Generic.List[string]]::new()
if ($config.browser.enabled_labs_experiments) {
    $existing.AddRange([string[]]$config.browser.enabled_labs_experiments)
}
$added = @()
foreach ($flag in $glicFlags) {
    if ($existing -notcontains $flag) { $existing.Add($flag); $added += $flag }
}
$config.browser.enabled_labs_experiments = $existing.ToArray()

if ($added.Count -gt 0) {
    Write-OK "Added lab flags: $($added -join ', ')"
} else {
    Write-OK "All lab flags already present"
}

# 1b. Locale
if (-not $config.intl) { $config | Add-Member -MemberType NoteProperty -Name "intl" -Value @{} -Force }
$config.intl.app_locale = "en-US"
$config.variations_safe_seed_locale = "en-US"
Write-OK "app_locale -> en-US"

# 1c. Permanent country
$config.browser | Add-Member -MemberType NoteProperty -Name "permanent_country" -Value "us" -Force
Write-OK "permanent_country -> us"

if (-not $DryRun) {
    $newJson = $config | ConvertTo-Json -Compress -Depth 100
    [System.IO.File]::WriteAllText($chromeStatePath, $newJson, $utf8NoBom)
    Write-OK "Local State updated"
}

# ===================================================================
# STEP 2 -- Profile Preferences
# ===================================================================
Write-Step "Step 2/3 -- Patching Profile Preferences..."

if (-not (Test-Path $chromePrefsPath)) {
    Write-Fail "Preferences not found: $chromePrefsPath"
    exit 1
}

if (-not $DryRun) {
    Copy-Item -Path $chromePrefsPath -Destination "$chromePrefsPath.bak" -Force
    Write-OK "Backup saved -> Preferences.bak"
}

$prefsText = [System.IO.File]::ReadAllText($chromePrefsPath, [System.Text.Encoding]::UTF8)

# 2a. countryid -> US
$prefsText = $prefsText -replace '"countryid_at_install":\d+', '"countryid_at_install":24428'
Write-OK "countryid_at_install -> 24428 (US)"

# 2b. Add top-level "glic" section
$glicSection = '"glic":{"completed_fre":1,"pinned_to_tabstrip":true,"rollout_eligibility":true,"user_enabled_actuation_on_web":true,"fre_was_dismissed_during_setup":true}'

if ($prefsText -notmatch '^\{[^}]*"glic"') {
    $replacement = '{' + $glicSection + ','
    $prefsText = $prefsText -replace '^\{', $replacement
    Write-OK "Added top-level glic section"
} else {
    Write-OK "glic section already exists"
}

# 2c. Ensure field values
$prefsText = $prefsText -replace '"completed_fre"\s*:\s*\d+', '"completed_fre":1'
$prefsText = $prefsText -replace '"pinned_to_tabstrip"\s*:\s*(true|false)', '"pinned_to_tabstrip":true'
$prefsText = $prefsText -replace '"rollout_eligibility"\s*:\s*(true|false)', '"rollout_eligibility":true'
$prefsText = $prefsText -replace '"user_enabled_actuation_on_web"\s*:\s*(true|false)', '"user_enabled_actuation_on_web":true'
$prefsText = $prefsText -replace '"fre_was_dismissed_during_setup"\s*:\s*(true|false)', '"fre_was_dismissed_during_setup":true'
Write-OK "All glic fields set correctly"

if (-not $DryRun) {
    [System.IO.File]::WriteAllText($chromePrefsPath, $prefsText, $utf8NoBom)
    Write-OK "Preferences updated"
}

# ===================================================================
# STEP 3 -- Desktop shortcut
# ===================================================================
if (-not $NoShortcut) {
    Write-Step "Step 3/3 -- Creating desktop shortcut..."

    $shortcutPath = "$desktopPath\Chrome (Gemini).lnk"
    $featureArgs = "--enable-features=GlicActor,GlicLiveMode,GlicRollout,GlicContextMenu,GlicWarming " +
                   "--disable-features=GlicCountryFiltering,GlicLocaleFiltering,GlicUserStatusCheck " +
                   "--glic-always-skip-fre"

    if (-not $DryRun) {
        $shell = New-Object -ComObject WScript.Shell
        $shortcut = $shell.CreateShortcut($shortcutPath)
        $shortcut.TargetPath = $chromeExePath
        $shortcut.Arguments = $featureArgs
        $shortcut.Description = "Chrome with Gemini force-enabled"
        $shortcut.Save()
        Write-OK "Shortcut created: $shortcutPath"
    }
    Write-OK "Args: $featureArgs"
} else {
    Write-OK "Skipped shortcut (--NoShortcut)"
}

# ===================================================================
# Summary
# ===================================================================
Write-Host ""
Write-Host "+------------------------------------------+" -ForegroundColor Cyan
if ($script:errors -eq 0) {
    Write-Host "|   Done -- all changes applied!          |" -ForegroundColor Green
} else {
    Write-Host "|   Done -- with $($script:errors) error(s)              |" -ForegroundColor Yellow
}
Write-Host "+------------------------------------------+" -ForegroundColor Cyan
Write-Host ""
Write-Host "What was changed:" -ForegroundColor Cyan
Write-Host "  [Local State]     GLIC lab experiments (chrome://flags)"
Write-Host "  [Local State]     app_locale -> en-US"
Write-Host "  [Local State]     variations_safe_seed_locale -> en-US"
Write-Host "  [Local State]     permanent_country -> us"
Write-Host "  [Preferences]     countryid_at_install -> 24428 (US)"
Write-Host "  [Preferences]     glic.completed_fre = 1"
Write-Host "  [Preferences]     glic.pinned_to_tabstrip = true"
Write-Host "  [Preferences]     glic.rollout_eligibility = true"
if (-not $NoShortcut) {
    Write-Host "  [Desktop]         Chrome (Gemini).lnk shortcut created"
}
Write-Host ""
Write-Host "Next steps:" -ForegroundColor Yellow
Write-Host "  1. Close ALL Chrome windows"
Write-Host "  2. Double-click [Chrome (Gemini)] on your desktop"
Write-Host "  3. Login to your Google account (if not already)"
Write-Host "  4. Navigate to chrome://glic/ to test"
Write-Host "  5. Check the toolbar for the Gemini icon"
Write-Host ""
Write-Warn "Note:"
Write-Warn "  - CN is NOT in Gemini's default country list."
Write-Warn "  - We disabled client-side country/locale filtering."
Write-Warn "  - If Gemini still doesn't appear, you may need a"
Write-Warn "    US VPN + US Google account (server-side check)."
Write-Host ""
