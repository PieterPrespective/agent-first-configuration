#Requires -Version 5.1
<#
.SYNOPSIS
    Rotate the Jira API token used by jira-w.

.DESCRIPTION
    Replaces the existing token file with a new token and verifies connectivity
    by running a simple Jira query. The old token is overwritten immediately.

.NOTES
    Token file: %APPDATA%\jira-skill\token
    Generate at: https://id.atlassian.com/manage-profile/security/api-tokens

.EXAMPLE
    .\rotate-token.ps1
    # Interactive - prompts for new token and verifies

.EXAMPLE
    .\rotate-token.ps1 -SkipVerify
    # Replace token without connectivity check
#>

param(
    [switch]$SkipVerify
)

$ErrorActionPreference = "Stop"

$tokenFile = Join-Path $env:APPDATA "jira-skill\token"

if (-not (Test-Path $tokenFile)) {
    Write-Host "ERROR: No existing token file at $tokenFile" -ForegroundColor Red
    Write-Host "Run setup-token.ps1 first for initial setup."
    exit 1
}

Write-Host ""
Write-Host "=== Jira Token Rotation ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "Current token file: $tokenFile"
Write-Host "Generate a new token at:" -ForegroundColor Yellow
Write-Host "  https://id.atlassian.com/manage-profile/security/api-tokens"
Write-Host ""

# Read new token
$secureToken = Read-Host "Paste your new Jira API token" -AsSecureString
$bstr = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureToken)
$newToken = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr)
[System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)

if ([string]::IsNullOrWhiteSpace($newToken)) {
    Write-Host "ERROR: Token cannot be empty." -ForegroundColor Red
    exit 1
}

# Back up old token (in memory only, for rollback)
$oldToken = [System.IO.File]::ReadAllText($tokenFile)

# Write new token
[System.IO.File]::WriteAllText($tokenFile, $newToken)
Write-Host "Token replaced." -ForegroundColor Green

# Verify connectivity
if (-not $SkipVerify) {
    Write-Host ""
    Write-Host "Verifying connectivity..." -ForegroundColor Cyan

    $wrapperPath = Get-Command jira-w -ErrorAction SilentlyContinue
    if (-not $wrapperPath) {
        Write-Host "WARNING: jira-w not found on PATH. Cannot verify. Token was still replaced." -ForegroundColor Yellow
    } else {
        try {
            $result = & jira-w issue list -q "project = ELOM ORDER BY created DESC" --plain --no-headers -a1 2>&1
            $exitCode = $LASTEXITCODE
            if ($exitCode -eq 0) {
                Write-Host "Connectivity verified - token is working." -ForegroundColor Green
            } else {
                Write-Host "ERROR: Verification failed (exit code $exitCode)." -ForegroundColor Red
                Write-Host "Output: $result" -ForegroundColor Red
                Write-Host ""
                $rollback = Read-Host "Restore previous token? (Y/n)"
                if ($rollback -notin @("n", "N", "no", "No")) {
                    [System.IO.File]::WriteAllText($tokenFile, $oldToken)
                    Write-Host "Previous token restored." -ForegroundColor Yellow
                } else {
                    Write-Host "New token kept despite verification failure." -ForegroundColor Yellow
                }
            }
        } catch {
            Write-Host "ERROR: Verification threw an exception: $_" -ForegroundColor Red
        }
    }
}

# Clear tokens from memory
$newToken = $null
$oldToken = $null
[System.GC]::Collect()

Write-Host ""
Write-Host "=== Token Rotation Complete ===" -ForegroundColor Green
Write-Host ""
