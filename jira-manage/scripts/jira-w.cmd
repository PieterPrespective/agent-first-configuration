@echo off
REM jira-w.cmd — Wrapper for jira-cli that reads the API token from a secure file.
REM Install to %LOCALAPPDATA%\jira-skill\jira-w.cmd and add that directory to user PATH.
REM
REM Token file: %APPDATA%\jira-skill\token
REM Permissions: icacls "%APPDATA%\jira-skill\token" /inheritance:r /grant:r "%USERNAME%:(R,W)"
REM
REM Custom subcommands:
REM   --components <PROJECT_KEY>   List project components via Jira REST API

setlocal EnableDelayedExpansion

set "TOKEN_FILE=%APPDATA%\jira-skill\token"

if not exist "%TOKEN_FILE%" (
    echo ERROR: Jira token file not found at %TOKEN_FILE% >&2
    echo. >&2
    echo Setup ^(PowerShell^): >&2
    echo   New-Item -ItemType Directory -Force -Path "$env:APPDATA\jira-skill" >&2
    echo   Set-Content -Path "$env:APPDATA\jira-skill\token" -Value "YOUR_API_TOKEN" -NoNewline >&2
    echo   icacls "$env:APPDATA\jira-skill\token" /inheritance:r /grant:r "$env:USERNAME:(R,W)" >&2
    exit /b 1
)

set /p JIRA_API_TOKEN=<"%TOKEN_FILE%"

REM --- Route to subcommand or passthrough ---
if "%~1"=="--components" goto :components
goto :passthrough

REM === Custom subcommand: --components <PROJECT_KEY> ===
:components
if "%~2"=="" (
    echo Usage: jira-w --components ^<PROJECT_KEY^> >&2
    exit /b 1
)
set "PROJECT_KEY=%~2"

REM Locate jira-cli config file (v1.7+ path first, then legacy)
set "JIRA_YML=%USERPROFILE%\.config\.jira\.config.yml"
if not exist "!JIRA_YML!" set "JIRA_YML=%APPDATA%\.jira.yml"
if not exist "!JIRA_YML!" (
    echo ERROR: jira-cli config not found. Checked: >&2
    echo   %USERPROFILE%\.config\.jira\.config.yml >&2
    echo   %APPDATA%\.jira.yml >&2
    echo Run 'jira init' first to configure jira-cli. >&2
    exit /b 1
)

REM Parse server and login from .jira.yml using PowerShell for reliable YAML parsing
for /f "usebackq delims=" %%S in (`powershell -NoProfile -Command "(Get-Content '!JIRA_YML!' | Where-Object { $_ -match '^server:\s' }) -replace '^server:\s*',''"`) do set "JIRA_SERVER=%%S"
for /f "usebackq delims=" %%L in (`powershell -NoProfile -Command "(Get-Content '!JIRA_YML!' | Where-Object { $_ -match '^login:\s' }) -replace '^login:\s*',''"`) do set "JIRA_LOGIN=%%L"

if "!JIRA_SERVER!"=="" (
    echo ERROR: Could not parse 'server' from !JIRA_YML! >&2
    exit /b 1
)
if "!JIRA_LOGIN!"=="" (
    echo ERROR: Could not parse 'login' from !JIRA_YML! >&2
    exit /b 1
)

REM Strip trailing slash from server URL
if "!JIRA_SERVER:~-1!"=="/" set "JIRA_SERVER=!JIRA_SERVER:~0,-1!"

REM Call Jira REST API for project components
set "API_URL=!JIRA_SERVER!/rest/api/3/project/!PROJECT_KEY!/components"
curl -s -u "!JIRA_LOGIN!:!JIRA_API_TOKEN!" -H "Accept: application/json" "!API_URL!" > "%TEMP%\jira-components-response.json" 2>"%TEMP%\jira-components-error.txt"
set "CURL_EXIT=!ERRORLEVEL!"

if not !CURL_EXIT!==0 (
    echo ERROR: curl request failed ^(exit code !CURL_EXIT!^) >&2
    type "%TEMP%\jira-components-error.txt" >&2
    del /q "%TEMP%\jira-components-response.json" 2>nul
    del /q "%TEMP%\jira-components-error.txt" 2>nul
    exit /b 1
)

REM Check for API error responses (e.g. 404 for invalid project)
REM Note: must check array type BEFORE errorMessages, because PowerShell evaluates
REM $array.errorMessages as @($null,$null,...) which is truthy for arrays with 2+ elements.
powershell -NoProfile -Command ^
    "$json = Get-Content '%TEMP%\jira-components-response.json' -Raw; " ^
    "try { " ^
    "  $obj = $json | ConvertFrom-Json; " ^
    "  if ($obj -is [array]) { " ^
    "    $obj | ForEach-Object { Write-Output $_.name } " ^
    "  } elseif ($obj.errorMessages -and $obj.errorMessages.Count -gt 0) { " ^
    "    $obj.errorMessages | ForEach-Object { [Console]::Error.WriteLine(\"ERROR: $_\") }; " ^
    "    exit 1 " ^
    "  } elseif ($obj.name) { " ^
    "    Write-Output $obj.name " ^
    "  } " ^
    "} catch { " ^
    "  [Console]::Error.WriteLine(\"ERROR: Failed to parse API response: $_\"); " ^
    "  exit 1 " ^
    "}"
set "PARSE_EXIT=!ERRORLEVEL!"

del /q "%TEMP%\jira-components-response.json" 2>nul
del /q "%TEMP%\jira-components-error.txt" 2>nul

set "JIRA_API_TOKEN="
exit /b !PARSE_EXIT!

REM === Default: pass through to jira-cli ===
:passthrough
jira %*
set "JIRA_API_TOKEN="
endlocal
