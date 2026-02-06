@echo off
REM post-commit-jira.cmd - Git post-commit hook that auto-comments on Jira issues.
REM
REM Parses Jira issue keys (e.g., ELOM-15, PROJ-123) from the commit message
REM and adds a comment to each referenced issue with the commit SHA and message.
REM
REM Installation:
REM   Copy this file to .git\hooks\post-commit (no extension) or .git\hooks\post-commit.cmd
REM   Note: Git on Windows will run .cmd hooks if named correctly.
REM
REM To enable:
REM   git config --local jira.hook-enabled true
REM
REM To disable:
REM   git config --local jira.hook-enabled false

setlocal EnableDelayedExpansion

REM Only run if explicitly enabled
for /f "usebackq delims=" %%H in (`git config --get jira.hook-enabled 2^>nul`) do set "HOOK_ENABLED=%%H"
if not "!HOOK_ENABLED!"=="true" exit /b 0

REM Check jira-w is available
where jira-w >nul 2>&1
if errorlevel 1 exit /b 0

REM Get commit info
for /f "usebackq delims=" %%S in (`git rev-parse --short HEAD`) do set "COMMIT_SHA=%%S"
for /f "usebackq delims=" %%M in (`git log -1 --format^="%%s" HEAD`) do set "COMMIT_MSG=%%M"
for /f "usebackq delims=" %%A in (`git log -1 --format^="%%an" HEAD`) do set "COMMIT_AUTHOR=%%A"
for /f "usebackq delims=" %%B in (`git rev-parse --abbrev-ref HEAD`) do set "BRANCH=%%B"

REM Extract Jira issue keys using PowerShell regex (2-10 uppercase + dash + digits)
for /f "usebackq delims=" %%K in (`powershell -NoProfile -Command "('!COMMIT_MSG!' | Select-String -Pattern '[A-Z]{2,10}-[0-9]+' -AllMatches).Matches.Value | Sort-Object -Unique"`) do (
    set "COMMENT=Commit !COMMIT_SHA! on branch !BRANCH! by !COMMIT_AUTHOR!: !COMMIT_MSG!"
    start /b "" cmd /c "jira-w issue comment add %%K -b"!COMMENT!" >nul 2>&1"
)

exit /b 0
