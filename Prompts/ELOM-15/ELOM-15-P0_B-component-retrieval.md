# ELOM-15-P0_B: Jira Component Retrieval via REST API

## Context

jira-cli (`ankitpokhrel/jira-cli`) has no built-in command to list project components. JQL cannot produce distinct values of any kind (DISTINCT was requested in 2009, GROUP BY was closed as "Won't Fix" in 2011). The Jira REST API provides a purpose-built endpoint that returns all components in a single call:

```
GET /rest/api/3/project/{key}/components
```

This detour adds component-listing capability to the jira-w wrapper so the skill can validate components before creating/editing issues, and so `.jira-config.md` can be auto-populated rather than manually maintained.

## Design Decision: Extend jira-w, Don't Add New Scripts

**Chosen approach:** Add a custom subcommand `--components <PROJECT_KEY>` to the existing `jira-w` / `jira-w.cmd` wrapper scripts. When `jira-w` sees `--components` as the first argument, it handles it internally via `curl`. All other invocations pass through to `jira` as before.

**Why not a separate script:**
- The existing permission `Bash(jira-w *)` already covers `jira-w --components ELOM` -- no new permission entries needed
- Token handling is centralized in one script
- One fewer script to install, document, and maintain

**Why not `Bash(curl *)`:**
- Far too broad -- would allow the agent to make arbitrary HTTP requests
- Violates the security model (agent should never construct auth headers directly)

## Implementation

### What the wrapper needs for the REST call

1. **API token** -- already read from the token file
2. **Server URL** -- stored in jira-cli's config: `~/.config/.jira.yml` (Unix) / `%APPDATA%\.jira.yml` (Windows)
3. **User email** -- stored in the same `.jira.yml` as the `login:` field
4. **curl** -- standard on both platforms (Windows 10+ ships with curl)

The wrapper script reads the server URL and login email from `.jira.yml` at invocation time (same as jira-cli does), never exposing them to the agent context.

### jira-w.cmd changes (Windows)

```
if "%~1"=="--components" (
    REM Parse server and login from %APPDATA%\.jira.yml
    REM Call: curl -s -u <login>:<token> -H "Accept: application/json"
    REM       <server>/rest/api/3/project/<KEY>/components
    REM Pipe through: extract name fields (lightweight parsing)
    goto :eof
)
```

Challenge: `.jira.yml` parsing in batch. The file format is simple flat YAML:
```yaml
server: https://unit040.atlassian.net
login: user@example.com
project:
  key: ELOM
  type: classic
```

Approach: use `findstr` or `for /f` to extract `server:` and `login:` lines. Alternatively, use a small PowerShell inline block for YAML parsing if `findstr` proves too fragile.

### jira-w changes (Unix)

```bash
if [[ "${1:-}" == "--components" ]]; then
    PROJECT_KEY="${2:?Usage: jira-w --components <PROJECT_KEY>}"
    SERVER=$(grep '^server:' ~/.config/.jira.yml | awk '{print $2}')
    LOGIN=$(grep '^login:' ~/.config/.jira.yml | awk '{print $2}')
    curl -s -u "${LOGIN}:${JIRA_API_TOKEN}" \
      -H "Accept: application/json" \
      "${SERVER}/rest/api/3/project/${PROJECT_KEY}/components" \
      | python3 -c "import sys,json; [print(c['name']) for c in json.load(sys.stdin)]" \
      2>/dev/null || jq '.[].name' 2>/dev/null
    exit $?
fi
```

### Output format

Plain text, one component name per line:
```
Convert Unity Project
Backend
Frontend
```

This is easy to parse and matches the `--plain` output style of jira-cli.

### Optional: JSON output flag

`jira-w --components <KEY> --json` could output the full component objects (id, name, description, lead) for richer skill usage. Not required for MVP.

## Skill / Subagent Updates

### SKILL.md additions

Add a "List Components" section:
```
### List Project Components

    jira-w --components <PROJECT_KEY>

Returns all components defined in the project, one per line.
Use this to validate component names before create/edit operations.
```

### cli-ref.md additions

Document the `--components` subcommand alongside existing command reference.

### Subagent jira.md updates

Update the "Validate components" rule:
- Current: "Validate components against `.jira-config.md`"
- New: "Validate components by running `jira-w --components <KEY>`. Fall back to `.jira-config.md` if the API call fails."

### .jira-config.md role change

`.jira-config.md` becomes a **fallback/cache** rather than the source of truth:
- Primary: `jira-w --components <KEY>` (live from Jira)
- Fallback: `.jira-config.md` (when offline or API fails)
- The setup process or skill could auto-populate `.jira-config.md` from the API

## Security Considerations

- The wrapper reads `.jira.yml` for server URL and login email -- these are not secrets (they're in the jira-cli config already). The agent never sees this file.
- curl is invoked within the wrapper script, not by the agent directly.
- Auth uses basic auth (`-u email:token`) scoped to the curl child process.
- No new permission entries required -- `Bash(jira-w *)` covers the new subcommand.

## Test Cases

| # | Test | Command | Expected |
|---|------|---------|----------|
| C1 | List components | `jira-w --components ELOM` | Returns component names, one per line |
| C2 | Invalid project | `jira-w --components NONEXIST` | Clear error message |
| C3 | Missing project key | `jira-w --components` | Usage message |
| C4 | Normal jira-w usage | `jira-w issue list -q "project=ELOM" --plain` | Unchanged behavior |
| C5 | Subagent uses it | `/jira-create Task in ELOM: test` | Agent calls --components to validate |

## File Changes

| File | Change |
|------|--------|
| `jira-manage/scripts/jira-w.cmd` | Add `--components` handler |
| `jira-manage/scripts/jira-w` | Add `--components` handler |
| `jira-manage/SKILL.md` | Add "List Components" section |
| `jira-manage/references/cli-ref.md` | Document `--components` subcommand |
| `.claude/agents/jira.md` | Update component validation rule |
| `.jira-config.md` | Update role description (fallback, not source of truth) |
| `setup-token.ps1` | Optionally auto-populate .jira-config.md components |
| `setup-token.sh` | Same |

## Execution Order

1. Update `jira-w` and `jira-w.cmd` with `--components` handler
2. Test locally: `jira-w --components ELOM`
3. Update `SKILL.md`, `cli-ref.md`, `jira.md` with new capability
4. Update `.jira-config.md` with actual ELOM components from API output
5. Re-run setup script to install updated wrapper globally
6. Test end-to-end via subagent
