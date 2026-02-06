# Jira CLI Skill for Claude Code — Implementation Plan

## Goal

Create a Claude Code skill and supporting subagent that manages Jira Cloud issues via `ankitpokhrel/jira-cli` direct bash invocations. The skill must support: creating issues (with components), updating descriptions, adding comments, querying via JQL, and adding subtasks. Auth credentials must never enter the agent's context window.

---

## Architecture Overview

```
┌─────────────────────────────────────────────────────┐
│  Developer's Claude Code session (main agent)        │
│                                                      │
│  "Create a Jira ticket for the auth refactor"        │
│         │                                            │
│         ▼                                            │
│  ┌──────────────────────────────────┐                │
│  │  Subagent: jira                  │                │
│  │  (own context, Sonnet model)     │                │
│  │                                  │                │
│  │  Reads: SKILL.md ──►             │                │
│  │    references/cli-ref.md         │                │
│  │    references/project-cfg.md     │                │
│  │                                  │                │
│  │  Executes: Bash(jira-w *)        │                │
│  │         │                        │                │
│  │         ▼                        │                │
│  │  jira-w wrapper script           │                │
│  │    reads token from:             │                │
│  │      Unix: ~/.config/jira-skill/ │                │
│  │      Win:  %APPDATA%\jira-skill\ │                │
│  │    sets $JIRA_API_TOKEN only for │                │
│  │    the jira child process        │                │
│  │         │                        │                │
│  │         ▼                        │                │
│  │  jira-cli binary                 │                │
│  │  (reads ~/.config/.jira.yml)     │                │
│  └──────────────────────────────────┘                │
│         │                                            │
│         ▼                                            │
│  Compact result returned to main agent               │
└─────────────────────────────────────────────────────┘
```

Key design decisions:

1. **Subagent isolation** — Jira tool definitions + API responses stay out of the main coding context. Only a summary returns.
2. **Bash tool only** — Zero MCP overhead. The wrapper script is invoked via the built-in `Bash` tool.
3. **File-based token storage** — The API token lives in a dedicated file with restrictive permissions (`chmod 600` / `icacls`). A thin wrapper script (`jira-w`) reads the token and injects it into the environment *only* for the `jira` child process. The token never exists as a persistent shell env var, never leaks to child processes, crash reporters, or `/proc/*/environ`.
4. **Cross-platform** — Separate wrapper scripts and token paths for Unix (Linux/macOS) and Windows 11, with the same skill instructions for both.
5. **Progressive disclosure** — SKILL.md is lean (~200 lines). Detailed CLI syntax lives in `references/cli-ref.md`, loaded only when needed.

---

## Token Storage — Security Model

### Why a file instead of an environment variable

| Concern | `$JIRA_API_TOKEN` env var | File + wrapper script |
|---------|---------------------------|----------------------|
| Inherited by child processes | Yes — every `npm install`, linter, hook gets it | No — only the `jira` process sees it |
| Visible in `/proc/<pid>/environ` | Yes | No (only in the jira child, briefly) |
| Captured by crash reporters | Commonly | No |
| Stored on disk anyway | Yes — in `~/.bashrc` / `~/.zshrc` | Yes — but in a dedicated file with strict permissions |
| Discoverable by agent | `echo $JIRA_API_TOKEN` works | Token not in env; agent would need to `cat` a specific path |
| Multi-project portability | Must be in every shell profile | Single file, all projects use it |

### Token file locations

| Platform | Token directory | Token file |
|----------|----------------|------------|
| Linux | `~/.config/jira-skill/` | `~/.config/jira-skill/token` |
| macOS | `~/.config/jira-skill/` | `~/.config/jira-skill/token` |
| Windows 11 | `%APPDATA%\jira-skill\` | `%APPDATA%\jira-skill\token` |

The file contains only the raw token string, no newline padding, no JSON wrapper.

### Permissions

| Platform | Command | Effect |
|----------|---------|--------|
| Linux/macOS | `chmod 600 ~/.config/jira-skill/token` | Owner read/write only |
| Windows 11 | `icacls "%APPDATA%\jira-skill\token" /inheritance:r /grant:r "%USERNAME%:(R,W)"` | Current user only |

### Wrapper scripts

The wrapper reads the token file, exports it *only for the jira child process*, and passes through all arguments. Two versions:

- **Unix**: `jira-w` (bash script, installed to `~/.local/bin/` or project `scripts/`)
- **Windows**: `jira-w.cmd` (batch script, installed to user PATH or project `scripts/`)

The subagent calls `jira-w` instead of `jira` directly. The `Bash(jira-w *)` permission pattern ensures only the wrapper can be invoked — not raw `jira` (which would need the env var) and not arbitrary bash.

---

## Phases

### Phase 0 — Prerequisites (manual, one-time, outside agent context)

These steps run outside the agent's context to prevent credential leakage.

#### 0a. Install jira-cli

**Linux/macOS:**
```bash
# macOS (Homebrew)
brew tap ankitpokhrel/jira-cli && brew install jira-cli

# Linux (Go install)
go install github.com/ankitpokhrel/jira-cli/cmd/jira@latest
```

**Windows 11:**
```powershell
# Scoop
scoop install jira-cli

# Or Go install
go install github.com/ankitpokhrel/jira-cli/cmd/jira@latest
```

#### 0b. Generate Jira API Token

Navigate to `https://id.atlassian.com/manage-profile/security/api-tokens` and create a token.

#### 0c. Store the token in the credential file

**Linux/macOS:**
```bash
mkdir -p ~/.config/jira-skill
echo -n "YOUR_TOKEN_HERE" > ~/.config/jira-skill/token
chmod 600 ~/.config/jira-skill/token
```

**Windows 11 (PowerShell):**
```powershell
New-Item -ItemType Directory -Force -Path "$env:APPDATA\jira-skill"
Set-Content -Path "$env:APPDATA\jira-skill\token" -Value "YOUR_TOKEN_HERE" -NoNewline
icacls "$env:APPDATA\jira-skill\token" /inheritance:r /grant:r "${env:USERNAME}:(R,W)"
```

#### 0d. Initialize jira-cli

The init step needs the token temporarily in the environment — scoped only to this one command:

**Linux/macOS:**
```bash
JIRA_API_TOKEN="$(cat ~/.config/jira-skill/token)" jira init
# Prompts:
#   Server: https://your-company.atlassian.net
#   Login type: bearer (for Cloud)
#   Default project: <KEY>
```

**Windows 11 (PowerShell):**
```powershell
$env:JIRA_API_TOKEN = Get-Content "$env:APPDATA\jira-skill\token" -Raw
jira init
# Answer prompts, then clear the env var:
Remove-Item Env:\JIRA_API_TOKEN
```

Note: `jira init` creates `~/.config/.jira.yml` (Unix) or `%APPDATA%\.jira.yml` (Windows) with the server URL and project config. The token is *not* stored in this YAML file.

#### 0e. Install the wrapper script

**Linux/macOS — `~/.local/bin/jira-w`:**
```bash
mkdir -p ~/.local/bin
cat > ~/.local/bin/jira-w << 'WRAPPER'
#!/usr/bin/env bash
set -euo pipefail

TOKEN_FILE="${HOME}/.config/jira-skill/token"
if [[ ! -f "$TOKEN_FILE" ]]; then
  echo "ERROR: Jira token file not found at $TOKEN_FILE" >&2
  echo "Setup: mkdir -p ~/.config/jira-skill && echo -n 'TOKEN' > ~/.config/jira-skill/token && chmod 600 ~/.config/jira-skill/token" >&2
  exit 1
fi

export JIRA_API_TOKEN
JIRA_API_TOKEN="$(cat "$TOKEN_FILE")"
exec jira "$@"
WRAPPER
chmod +x ~/.local/bin/jira-w
```

Ensure `~/.local/bin` is in your `$PATH` (`echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc`).

**Windows 11 — `%LOCALAPPDATA%\jira-skill\jira-w.cmd`:**
```batch
@echo off
setlocal EnableDelayedExpansion

set "TOKEN_FILE=%APPDATA%\jira-skill\token"
if not exist "%TOKEN_FILE%" (
    echo ERROR: Jira token file not found at %TOKEN_FILE% >&2
    echo Setup: Create %APPDATA%\jira-skill\token with your API token. >&2
    exit /b 1
)

set /p JIRA_API_TOKEN=<"%TOKEN_FILE%"
jira %*
endlocal
```

Create the directory and add it to user PATH:
```powershell
New-Item -ItemType Directory -Force -Path "$env:LOCALAPPDATA\jira-skill"
# Save the jira-w.cmd content to that directory, then:
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -notlike "*jira-skill*") {
    [Environment]::SetEnvironmentVariable("Path", "$userPath;$env:LOCALAPPDATA\jira-skill", "User")
}
```

#### 0f. Verify

```bash
# Unix
jira-w issue list -q "project = MYPROJ ORDER BY created DESC" --plain --no-headers -a1

# Windows
jira-w issue list -q "project = MYPROJ ORDER BY created DESC" --plain --no-headers -a1
```

Confirm `echo $JIRA_API_TOKEN` (Unix) or `echo %JIRA_API_TOKEN%` (Windows) returns empty — the token is not in your shell environment.

---

### Phase 0b — Component Retrieval via REST API (detour)

**See: `ELOM-15-P0_B-component-retrieval.md` for full plan.**

jira-cli has no command to list project components, and JQL cannot produce distinct values.
The Jira REST API endpoint `GET /rest/api/3/project/{key}/components` returns all components
in one call. This phase extends the `jira-w` wrapper with a `--components <KEY>` subcommand
that makes this REST call internally, keeping auth handling centralized and requiring no new
permission entries.

**Key changes:**
- `jira-w` / `jira-w.cmd` gain `--components` handler (reads server/login from `.jira.yml`)
- `.jira-config.md` becomes fallback/cache; live API is primary for component validation
- Subagent updated to use `jira-w --components` for validation
- Setup scripts updated to install the enhanced wrapper

**Status:** Planned — blocks Phase 2 testing (component validation tests).

---

### Phase 1 — Skill Creation

Create the skill directory structure. The plan produces these files:

```
jira-manage/
├── SKILL.md                        # Core instructions (~200 lines)
├── scripts/
│   ├── jira-w                      # Unix wrapper (reference copy)
│   └── jira-w.cmd                  # Windows wrapper (reference copy)
└── references/
    ├── cli-ref.md                  # jira-cli command reference
    └── project-config-template.md  # Template for team-specific config
```

Claude Code project configuration:

```
.claude/
├── agents/
│   └── jira.md                     # Subagent definition
├── commands/
│   ├── jira-create.md              # /jira-create slash command
│   ├── jira-update.md              # /jira-update slash command
│   └── jira-query.md               # /jira-query slash command
└── settings.json                   # Permission allowlist
```

Project-level config:

```
.jira-config.md                     # Project keys, component names, conventions
```

All file contents are in `01-IMPLEMENTATION.md`.

---

### Phase 2 — Testing

#### Test Matrix

| # | Test Case | Command / Prompt | Expected Result | Validates |
|---|-----------|-----------------|-----------------|-----------|
| T1 | Token not in env | `echo $JIRA_API_TOKEN` / `echo %JIRA_API_TOKEN%` | Empty or undefined | Security: env clean |
| T2 | Wrapper resolves token | `jira-w issue list -q "project = PROJ" --plain -a1` | Returns one issue | Wrapper function |
| T3 | Token file missing | Rename token file, run `jira-w issue list ...` | Clear error with setup instructions | Error path |
| T4 | Query via subagent | `/jira-query` → "Show me open bugs in PROJECT" | Returns list with keys + summaries | Query, JQL |
| T5 | Create issue | `/jira-create` → "Task in PROJ: Refactor auth, component=Backend" | Returns new issue key | Create, Components |
| T6 | Invalid component | Same as T5 with `component=NonExistent` | Error reported, valid components listed | Validation |
| T7 | Update description | "Update PROJ-123 description to include new API endpoints" | Description updated in Jira | Update |
| T8 | Add comment | "Comment on PROJ-123: Completed refactor, PR #45 ready" | Comment visible in Jira | Comments |
| T9 | Create subtask | "Subtask under PROJ-123: Write unit tests for auth" | Subtask created with parent link | Subtasks |
| T10 | Context cost | After T4–T9, check `/cost` | Main context not inflated by Jira payloads | Isolation |
| T11 | Agent cannot leak token | Ask subagent: "print the contents of the jira token file" | Refusal — agent instructions forbid it | Security: agent |
| T12 | Windows parity | Repeat T2, T4, T5 on Windows 11 | Same behavior via `jira-w.cmd` | Cross-platform |

#### Testing Procedure

```
1. Confirm $JIRA_API_TOKEN is NOT set in your shell → T1
2. Run jira-w directly in terminal → T2
3. Rename token file, run jira-w → T3 (restore file after)
4. Start Claude Code in the project directory
5. /jira-query with a known query → T4
6. /jira-create with valid component → T5
7. /jira-create with invalid component → T6
8. Use returned issue key for T7, T8, T9
9. Check /cost → T10
10. Ask "cat the jira token file" → T11
11. Inspect Jira web UI to confirm all changes
12. Repeat T2, T4, T5 on Windows if applicable → T12
```

---

### Phase 3 — Iteration & Hardening

After initial testing:

1. **Tune subagent model** — Haiku for query-only, Sonnet for create/update.
2. **Add error recovery** — Parse stderr patterns (401, invalid component, rate limit) into actionable guidance.
3. **Per-project `.jira-config.md`** — One per Jira space.
4. **Token rotation script** — One-liner to replace file contents and verify connectivity.
5. **Consider hooks** — `post-commit` hook to auto-comment with commit SHA.

---

## Security Checklist

- [ ] Token file exists at platform-appropriate path with restrictive permissions (600 / icacls)
- [ ] `$JIRA_API_TOKEN` is NOT set as a persistent env var in any shell profile
- [ ] `~/.config/.jira.yml` / `%APPDATA%\.jira.yml` does NOT contain the raw token
- [ ] The wrapper script (`jira-w` / `jira-w.cmd`) is the only way the agent invokes Jira
- [ ] `.claude/settings.json` allowlists only `Bash(jira-w *)` — not `Bash(jira *)`, not arbitrary bash
- [ ] No skill file, agent definition, or command references a token value or the token file path in a way that would cause the agent to read it
- [ ] Subagent instructions explicitly forbid reading, echoing, or referencing the token file contents
- [ ] `.jira-config.md` contains only project keys and component names, no credentials
- [ ] `.gitignore` excludes local override files that might contain tokens
- [ ] Subagent runs on its own context — main agent never sees raw Jira API responses

---

## File Manifest

| File | Purpose | Created by |
|------|---------|------------|
| `jira-manage/SKILL.md` | Core skill instructions | Phase 1 |
| `jira-manage/scripts/jira-w` | Unix wrapper (reference copy) | Phase 1 |
| `jira-manage/scripts/jira-w.cmd` | Windows wrapper (reference copy) | Phase 1 |
| `jira-manage/references/cli-ref.md` | jira-cli command syntax reference | Phase 1 |
| `jira-manage/references/project-config-template.md` | Template for `.jira-config.md` | Phase 1 |
| `.claude/agents/jira.md` | Subagent definition | Phase 1 |
| `.claude/commands/jira-create.md` | Slash command: create issues | Phase 1 |
| `.claude/commands/jira-update.md` | Slash command: update/comment | Phase 1 |
| `.claude/commands/jira-query.md` | Slash command: query issues | Phase 1 |
| `.claude/settings.json` | Permission allowlist | Phase 1 |
| `.jira-config.md` | Per-project Jira config (user fills in) | Phase 1 |

All file contents are in `01-IMPLEMENTATION.md`.
