#Requires -Version 5.1
<#
.SYNOPSIS
    One-time setup for the Jira CLI skill: token storage, wrapper install, and jira init.

.DESCRIPTION
    Complete setup script that:
    1. Stores a Jira Cloud API token in a secure per-user file
    2. Installs the jira-w.cmd wrapper globally to %LOCALAPPDATA%\jira-skill\
    3. Adds that directory to the user PATH (if not already present)
    4. Optionally runs 'jira init' to configure the jira-cli connection

    The wrapper script (jira-w.cmd) is project-agnostic - it only handles auth.
    Each project provides its own .jira-config.md for project-specific settings.

.NOTES
    Token file:    %APPDATA%\jira-skill\token
    Wrapper:       %LOCALAPPDATA%\jira-skill\jira-w.cmd
    Permissions:   Current user read/write only (inheritance disabled)
    Generate at:   https://id.atlassian.com/manage-profile/security/api-tokens

.EXAMPLE
    .\setup-token.ps1
    # Interactive - prompts for token, installs wrapper, offers jira init

.EXAMPLE
    .\setup-token.ps1 -SkipInit
    # Store token and install wrapper, skip jira init

.EXAMPLE
    .\setup-token.ps1 -SkipWrapper
    # Store token only, skip wrapper install and jira init
#>

param(
    [switch]$SkipInit,
    [switch]$SkipWrapper
)

$ErrorActionPreference = "Stop"
$runJiraInit = $false

$tokenDir    = Join-Path $env:APPDATA "jira-skill"
$tokenFile   = Join-Path $tokenDir "token"
$wrapperDir  = Join-Path $env:LOCALAPPDATA "jira-skill"
$wrapperFile = Join-Path $wrapperDir "jira-w.cmd"

# Resolve the reference wrapper script bundled with this project
$scriptDir       = Split-Path -Parent $MyInvocation.MyCommand.Path
$sourceWrapper   = Join-Path $scriptDir "jira-w.cmd"

Write-Host ""
Write-Host "=== Jira CLI Skill - One-Time Setup ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "This script performs the following:"
Write-Host "  1. Store your Jira API token securely"
Write-Host "  2. Install the jira-w.cmd wrapper globally"
Write-Host "  3. Add wrapper to user PATH"
Write-Host "  4. (Optional) Run 'jira init' to configure connection"
Write-Host ""
Write-Host "Generate a token at:" -ForegroundColor Yellow
Write-Host "  https://id.atlassian.com/manage-profile/security/api-tokens"
Write-Host ""

# ── Step 1: Token ──────────────────────────────────────────────────────────────

Write-Host "--- Step 1: API Token ---" -ForegroundColor Cyan

if (Test-Path $tokenFile) {
    Write-Host "A token file already exists at: $tokenFile" -ForegroundColor Yellow
    $overwrite = Read-Host "Overwrite? (y/N)"
    if ($overwrite -notin @("y", "Y", "yes", "Yes")) {
        Write-Host "Keeping existing token." -ForegroundColor Green
        $token = [System.IO.File]::ReadAllText($tokenFile)
    }
}

if (-not $token) {
    $secureToken = Read-Host "Paste your Jira API token" -AsSecureString
    $bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
    $token = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
    [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

    if ([string]::IsNullOrWhiteSpace($token)) {
        Write-Host "ERROR: Token cannot be empty." -ForegroundColor Red
        exit 1
    }

    # Create directory
    if (-not (Test-Path $tokenDir)) {
        New-Item -ItemType Directory -Force -Path $tokenDir | Out-Null
        Write-Host "Created directory: $tokenDir"
    }

    # Write token (no trailing newline)
    [System.IO.File]::WriteAllText($tokenFile, $token)
    Write-Host "Token written to: $tokenFile"

    # Set restrictive permissions: current user only, no inheritance
    $icaclsGrant = "$($env:USERNAME):(R,W)"
    icacls $tokenFile /inheritance:r /grant:r $icaclsGrant | Out-Null
    Write-Host "Permissions set: $env:USERNAME read/write only" -ForegroundColor Green
}

Write-Host ""

# ── Step 2: Wrapper Install ───────────────────────────────────────────────────

if (-not $SkipWrapper) {
    Write-Host "--- Step 2: Wrapper Install ---" -ForegroundColor Cyan

    # Create wrapper directory
    if (-not (Test-Path $wrapperDir)) {
        New-Item -ItemType Directory -Force -Path $wrapperDir | Out-Null
        Write-Host "Created directory: $wrapperDir"
    }

    # Copy or update wrapper
    $installWrapper = $true
    if (Test-Path $wrapperFile) {
        $existingHash = (Get-FileHash $wrapperFile -Algorithm SHA256).Hash
        $sourceHash   = (Get-FileHash $sourceWrapper -Algorithm SHA256).Hash
        if ($existingHash -eq $sourceHash) {
            Write-Host "jira-w.cmd already installed and up to date." -ForegroundColor Green
            $installWrapper = $false
        } else {
            Write-Host "jira-w.cmd exists but differs from source - updating." -ForegroundColor Yellow
        }
    }

    if ($installWrapper) {
        if (-not (Test-Path $sourceWrapper)) {
            Write-Host "ERROR: Reference wrapper not found at: $sourceWrapper" -ForegroundColor Red
            Write-Host "Expected jira-w.cmd alongside this setup script." -ForegroundColor Red
            exit 1
        }
        Copy-Item -Path $sourceWrapper -Destination $wrapperFile -Force
        Write-Host "Installed: $wrapperFile" -ForegroundColor Green
    }

    # ── Step 3: Add to PATH ───────────────────────────────────────────────────

    Write-Host ""
    Write-Host "--- Step 3: User PATH ---" -ForegroundColor Cyan

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -like "*$wrapperDir*") {
        Write-Host "PATH already contains: $wrapperDir" -ForegroundColor Green
    } else {
        [Environment]::SetEnvironmentVariable("Path", "$userPath;$wrapperDir", "User")
        # Also update current session so jira-w is immediately available
        $env:Path = "$env:Path;$wrapperDir"
        Write-Host "Added to user PATH: $wrapperDir" -ForegroundColor Green
        Write-Host "  (Active in new terminal windows. Current session also updated.)" -ForegroundColor DarkGray
    }

    # Verify wrapper is reachable
    $wrapperCheck = Get-Command jira-w -ErrorAction SilentlyContinue
    if ($wrapperCheck) {
        Write-Host "Verified: jira-w resolves to $($wrapperCheck.Source)" -ForegroundColor Green
    } else {
        Write-Host "WARNING: jira-w not found on PATH. You may need to restart your terminal." -ForegroundColor Yellow
    }

    Write-Host ""
}

# ── Step 4: jira init ─────────────────────────────────────────────────────────

$shouldInit = $false
if (-not $SkipInit) {
    Write-Host "--- Step 4: jira init ---" -ForegroundColor Cyan
    $runInit = Read-Host "Run 'jira init' now to configure jira-cli? (Y/n)"
    $shouldInit = ($runInit -notin @("n", "N", "no", "No"))
}

if ($shouldInit) {
    $jiraPath = Get-Command jira -ErrorAction SilentlyContinue
    if (-not $jiraPath) {
        Write-Host "ERROR: 'jira' not found in PATH." -ForegroundColor Red
        Write-Host "Install: go install github.com/ankitpokhrel/jira-cli/cmd/jira@latest" -ForegroundColor Yellow
        exit 1
    }

    Write-Host ""
    Write-Host "Starting 'jira init' - answer the prompts below." -ForegroundColor Cyan
    Write-Host "  Server:     https://your-company.atlassian.net"
    Write-Host "  Login type: bearer (for Jira Cloud)"
    Write-Host "  Project:    your default project key (e.g. ELOM)"
    Write-Host ""

    # Inject token only for the jira init process
    $env:JIRA_API_TOKEN = $token
    try {
        jira init
    }
    finally {
        Remove-Item Env:\JIRA_API_TOKEN -ErrorAction SilentlyContinue
    }
}

# Clear token from memory
$token = $null
[System.GC]::Collect()

Write-Host ""
Write-Host "=== Setup Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "What was configured:"
Write-Host "  Token:   $tokenFile"
if (-not $SkipWrapper) {
    Write-Host "  Wrapper: $wrapperFile"
    Write-Host "  PATH:    $wrapperDir"
}
Write-Host ""
Write-Host "IMPORTANT:" -ForegroundColor Yellow
Write-Host "  Restart your terminal (or open a new one) for PATH changes to take effect."
Write-Host "  The 'jira-w' command will not be available until then."
Write-Host ""
Write-Host "Then test with:"
Write-Host '  jira-w issue list -q "project = ELOM" --plain'
Write-Host ""
