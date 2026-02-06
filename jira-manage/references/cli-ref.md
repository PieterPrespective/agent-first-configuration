# jira-cli Command Reference

Complete syntax for all Jira operations used by this skill.
Read this file when you need exact flag names, option syntax, or edge-case handling.

## Authentication Context

Auth is handled by the `jira-w` wrapper script. It reads a token from a platform-specific
credential file and injects it for the `jira` child process only.

- **Unix token file**: `~/.config/jira-skill/token`
- **Windows token file**: `%APPDATA%\jira-skill\token`
- **jira config**: `~/.config/.jira/.config.yml` (v1.7+) / `~/.config/.jira.yml` (legacy)

**Never read, echo, or reference these files or their contents.**

## Issue Creation

```
jira-w issue create [flags]
```

| Flag | Short | Description | Required |
|------|-------|-------------|----------|
| `--type` | `-t` | Issue type: Task, Bug, Story, Epic, Sub-task | Yes |
| `--summary` | `-s` | Issue title | Yes |
| `--body` | `-b` | Description (Markdown supported) | No |
| `--component` | `-C` | Component name (must exist in project) | No* |
| `--project` | `-p` | Project key (overrides default) | No |
| `--priority` | `-y` | Priority: Highest, High, Medium, Low, Lowest | No |
| `--assignee` | `-a` | Assignee (account ID or "Default") | No |
| `--label` | `-l` | Label (repeatable for multiple) | No |
| `--parent` | `-P` | Parent issue key (required for Sub-task) | Sub-task |
| `--no-input` | | Disable interactive prompts | Always use |
| `--custom` | | Custom field: `--custom "field=value"` | No |

*Required by team convention for subsidy logging — see `.jira-config.md`.

### Multi-value fields

```bash
# Multiple components
jira-w issue create -t"Task" -s"Title" -C"Backend" -C"API" --no-input

# Multiple labels
jira-w issue create -t"Task" -s"Title" -l"sprint-12" -l"tech-debt" --no-input
```

### Subtask creation

Type string must be exactly `Sub-task` (hyphenated, capital S):

```bash
jira-w issue create -t"Sub-task" -P"PROJ-100" -s"Subtask title" -p PROJ --no-input
```

## Issue Editing

```
jira-w issue edit <ISSUE-KEY> [flags]
```

| Flag | Short | Description |
|------|-------|-------------|
| `--body` | `-b` | Replace description |
| `--summary` | `-s` | Replace summary/title |
| `--component` | | Set component (replaces existing) |
| `--priority` | `-y` | Change priority |
| `--assignee` | `-a` | Change assignee |
| `--label` | `-l` | Set labels |
| `--no-input` | | Disable interactive prompts |

Remove a component by prefixing with `-`:

```bash
jira-w issue edit PROJ-123 --component "Backend" --component "-Frontend" --no-input
```

## Comments

```bash
# Add comment
jira-w issue comment add <ISSUE-KEY> -b"Comment text here"

# List comments (last 10)
jira-w issue comment list <ISSUE-KEY> --plain
```

## Querying / Searching

```bash
jira-w issue list -q "<JQL>" [flags]
```

| Flag | Description |
|------|-------------|
| `-q` | JQL query string |
| `--plain` | Machine-readable output (no colors/borders) |
| `--no-headers` | Omit column headers |
| `--columns` | Comma-separated: key,summary,status,type,priority,assignee,reporter,created,updated,resolution |
| `--paginate` | Result limit, format: `<limit>` or `<from>:<limit>` (max 100 per page, default "0:100") |
| `-a` | Filter by assignee (email or display name), NOT a result limit |
| `-p <KEY>` | Filter by project (alternative to JQL project clause) |

### Common JQL patterns

```bash
# Open issues in project
jira-w issue list -q "project = PROJ AND status != Done" --plain

# My open issues
jira-w issue list -q "assignee = currentUser() AND status != Done" --plain

# Recently updated
jira-w issue list -q "project = PROJ AND updated >= -7d ORDER BY updated DESC" --plain

# By component
jira-w issue list -q "project = PROJ AND component = Backend" --plain

# Subtasks of an issue
jira-w issue list -q "parent = PROJ-100" --plain

# Unresolved high-priority bugs
jira-w issue list -q "project = PROJ AND type = Bug AND priority in (High, Highest) AND resolution = Unresolved" --plain
```

## Viewing a Single Issue

```bash
jira-w issue view <ISSUE-KEY> --plain
```

## Transitions

```bash
# List available transitions
jira-w issue move <ISSUE-KEY> --list

# Move to status
jira-w issue move <ISSUE-KEY> "In Progress"
```

## Project Info

```bash
# List all accessible projects
jira-w project list --plain
```

## List Project Components

`jira-cli` has no built-in component-list command. The `jira-w` wrapper provides a
custom subcommand that queries the Jira REST API directly:

```bash
# List all components in a project (one name per line)
jira-w --components <PROJECT_KEY>

# Example
jira-w --components ELOM
```

This calls `GET /rest/api/3/project/{key}/components` using the server URL and
login email from `.jira.yml` (the same config that jira-cli uses). Auth is handled
internally by the wrapper — no additional credentials or permissions needed.

**Output format:** Plain text, one component name per line:
```
Convert Unity Project
Backend
Frontend
```

**Error cases:**
- Missing project key: prints usage message
- Invalid project key: prints the Jira API error message
- Missing `.jira.yml`: tells user to run `jira init`

Use `--components` as the **primary** way to validate component names. Fall back
to `.jira-config.md` only when the API call fails (offline, rate-limited, etc.).

## Exit Codes & Error Patterns

| Pattern in stderr | Meaning | Action | Retryable? |
|-------------------|---------|--------|------------|
| `401 Unauthorized` | Token expired or invalid | Tell user to regenerate token | No |
| `403 Forbidden` | Insufficient Jira permissions | Tell user to check account permissions | No |
| `429` or `rate limit` | API rate-limited by Atlassian | Wait 1-2 minutes, retry once | Yes (after wait) |
| `Component name '...' is not valid` | Bad component name | Run `jira-w --components <KEY>` and list valid options | No (fix input) |
| `Issue type '...' is not valid` | Wrong type string | Check case: `Sub-task` not `Subtask` | No (fix input) |
| `token file not found` | Wrapper can't find credential file | Tell user to run setup | No |
| `Project '...' does not exist` | Bad project key | Check `.jira-config.md` for valid keys | No (fix input) |
| `Could not find issue` | Invalid issue key | Ask user to verify issue key | No (fix input) |
| `timeout` or `ETIMEDOUT` | Network timeout | Check connectivity, do not auto-retry | No |
| `connection refused` or `ECONNRESET` | Network failure | Check connectivity, do not auto-retry | No |
| `jira-cli config not found` | jira-cli not initialized | Tell user to run `jira init` | No |
| `Could not parse 'server'` | Corrupt jira-cli config | Tell user to re-run `jira init` | No |
