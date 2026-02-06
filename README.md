# Agent-First Configuration

A starter repository that gives [Claude Code](https://docs.anthropic.com/en/docs/claude-code) four ready-to-use skills: a **Development Diary**, a **Knowledge Base**, **Jira issue management**, and **Issue Management** (activity lifecycle). Once set up, you interact with all four through natural-language slash commands inside Claude Code -- no coding required.

---

## What's Inside

### 1. Dev Diary Agent (`/devdiary`)

A per-issue development diary. Every time you work on a task you can record what you planned, what you did, what broke, and what you learned -- all stored in a searchable database that persists across sessions.

**What it does:**
- **Search** across all diary entries for any issue
- **Log entries** of different types: plan, work, bug, issue, challenge, learning, test, review
- **Track issues** with a registry that links entries together
- **Import** diary data from external databases (preview, stage, convert, migrate)
- **Offload learnings** to the Knowledge Base (see below)

**Example commands:**
```
/devdiary ASSIGNMENT: Search
query: performance optimization

/devdiary ASSIGNMENT: Create Diary Entry
issue_id: PROJ-42
entry_type: work
content: Implemented the new validation logic for user input...

/devdiary ASSIGNMENT: Get Details
issue_id: PROJ-42
```

### 2. Knowledge Agent (`/knowledge`)

An organizational knowledge base for tools, workflows, and technical know-how. Learnings captured during development work are processed, categorized, and made searchable so future sessions can benefit from past discoveries.

**What it does:**
- **Query knowledge** in natural language ("tell me about mesh editing tools")
- **Save new learnings** as you work
- **Process raw learnings** into structured, categorized entries
- **List tracked tools** and their learning counts
- **Import** knowledge from external databases

**Example commands:**
```
/knowledge tell me about DES simulation
/knowledge what tools are we tracking?
/knowledge save: The Unity assembly definition must reference the test framework explicitly
/knowledge process learnings
```

### 3. Jira Skill (`/jira-create`, `/jira-query`, `/jira-update`)

Create, search, and update Jira Cloud issues without leaving Claude Code. Uses a secure wrapper (`jira-w`) that keeps your API token out of the conversation.

**What it does:**
- **Create issues and subtasks** with proper types, components, and descriptions
- **Search issues** using natural language or raw JQL
- **Update issues** -- change fields, add comments, transition status
- **Validate components** live against the Jira REST API

**Example commands:**
```
/jira-create Task: Add input validation to the login form, component: Convert
/jira-query my open issues
/jira-query open bugs in ELOM
/jira-update ELOM-42 add comment: Fixed in commit abc123
```

### 4. Issue Management (`/issue-plan`, `/issue-track`, `/issue-complete`)

Manage the full lifecycle of development activities: plan new work, track issues discovered along the way, and generate completion reports. Integrates with the Jira skill for issue creation and the Dev Diary for automatic logging.

**What it does:**
- **Plan activities** (`/issue-plan`) -- create structured assignment or research plans with Jira integration. A dedicated sub-agent resolves an issue ID (new Jira issue, existing issue, or custom ID), generates plan documents from templates, and initializes an issue tracking log. Plans are stored in `Prompts/{issueID}/`.
- **Track discovered issues** (`/issue-track`) -- when you find something unrelated to current work, log it immediately. For Jira projects, a new task is created automatically with full context (branch, commit, description). For custom IDs, the issue is appended to a local tracking file.
- **Complete activities** (`/issue-complete`) -- generate a completion report summarizing what was accomplished, files changed, git state, new issues created, and deviations from the plan. For Jira issues, a completion comment is added and the issue can be transitioned to Done.

**Example commands:**
```
/issue-plan Create a logging utility for the auth module
/issue-plan path/to/existing-outline.md
/issue-track Config parser doesn't handle unicode filenames
/issue-complete ELOM-19
```

**Architecture:** `/issue-plan` uses a dedicated sub-agent (sonnet model) for the heavyweight plan creation workflow (Jira API calls, user interaction, multi-file generation). `/issue-track` and `/issue-complete` run inline in the main agent context for speed and because they need access to the current session state.

---

## Prerequisites

| Requirement | What it is | Where to get it |
|---|---|---|
| **Claude Code** | Anthropic's CLI for Claude, with MCP server support | [docs.anthropic.com](https://docs.anthropic.com/en/docs/claude-code) |
| **Dolt** | A version-control database (like Git, but for data) | [doltdb.com](https://www.dolthub.com/repositories) |
| **Node.js** | Required to run the validation hooks | [nodejs.org](https://nodejs.org/) |
| **jira-cli** | Go-based Jira command-line client (only needed for the Jira skill) | `go install github.com/ankitpokhrel/jira-cli/cmd/jira@latest` |

---

## Setup

### Step 1: Clone the Repository

```bash
git clone <this-repo-url>
cd agent-first-configuration
```

### Step 2: Install Dolt

Download and install Dolt for your platform:

- **Windows:** download the MSI from [github.com/dolthub/dolt/releases](https://github.com/dolthub/dolt/releases) -- the default install path is `C:\Program Files\Dolt\bin\dolt.exe`
- **macOS:** `brew install dolt`
- **Linux:** `curl -L https://github.com/dolthub/dolt/releases/latest/download/install.sh | sudo bash`

If your Dolt installation is **not** at `C:\Program Files\Dolt\bin\dolt.exe`, edit the `DOLT_EXECUTABLE_PATH` entries in `.mcp.json` to match your system.

### Step 3: Set Up the Jira Skill (optional)

If you want Jira integration, run the one-time setup script. This stores your API token securely and installs the `jira-w` wrapper on your PATH.

**Windows (PowerShell):**
```powershell
.\jira-manage\scripts\setup-token.ps1
```

**macOS / Linux:**
```bash
./jira-manage/scripts/setup-token.sh
```

The script will:
1. Ask you to paste your Jira API token (generate one at [id.atlassian.com](https://id.atlassian.com/manage-profile/security/api-tokens))
2. Store it in a secure per-user file (not in the project folder)
3. Install the `jira-w` wrapper command globally
4. Optionally run `jira init` to connect jira-cli to your Jira Cloud instance

After setup, **restart your terminal** so the PATH changes take effect.

Then configure your project by editing `.jira-config.md` in the project root -- set your project key, components, and conventions. This file contains no credentials and is safe to commit.

### Step 4: Open in Claude Code

Open the project folder in Claude Code. The two Embranch MCP servers (`psdd` for the diary, `pskd` for knowledge) start automatically via `.mcp.json`. No extra configuration needed.

On first run, the databases will be empty. The agents create their collections automatically when you first use them.

---

## How It All Fits Together

```
You (in Claude Code)
  |
  |-- /devdiary ...    -->  Dev Diary Agent   -->  Embranch (psdd)  -->  ChromaDB + Dolt
  |-- /knowledge ...   -->  Knowledge Agent   -->  Embranch (pskd)  -->  ChromaDB + Dolt
  |-- /jira-create     -->  Jira Agent        -->  jira-w wrapper   -->  Jira Cloud API
  |-- /jira-query      -->  Jira Reader       -->  jira-w wrapper   -->  Jira Cloud API
  |-- /jira-update     -->  Jira Agent        -->  jira-w wrapper   -->  Jira Cloud API
  |-- /issue-plan      -->  Issue Planner     -->  jira-w + git     -->  Prompts/{issueID}/
  |-- /issue-track     -->  (inline)          -->  jira-w + files   -->  Prompts/{issueID}/
  |-- /issue-complete   -->  (inline)          -->  git + files      -->  Prompts/{issueID}/
```

- **Embranch** is an MCP server that combines ChromaDB (a vector database for semantic search) with Dolt (version control for the data). This means your diary and knowledge entries are searchable by meaning, not just keywords, and every change is tracked with full history.
- **jira-w** is a thin wrapper around jira-cli that securely injects your API token without exposing it in the conversation.
- **Validation hooks** run automatically before each database operation to enforce data integrity (e.g., diary entries must have an issue ID and entry type; protected collections cannot be deleted).
- **Logging hooks** run after each database operation and write to local log files for debugging.

---

## Project Structure

```
.
├── .claude/
│   ├── agents/
│   │   ├── dev-diary-agent.md              # Dev Diary sub-agent instructions
│   │   ├── prespective-knowledge-agent.md  # Knowledge sub-agent instructions
│   │   ├── jira.md                         # Jira write agent (create/update)
│   │   ├── jira-reader.md                  # Jira read-only agent (queries)
│   │   └── issue-planner.md               # Issue plan creation agent
│   ├── commands/
│   │   ├── devdiary.md                     # /devdiary skill definition
│   │   ├── knowledge.md                    # /knowledge skill definition
│   │   ├── jira-create.md                  # /jira-create skill definition
│   │   ├── jira-query.md                   # /jira-query skill definition
│   │   ├── jira-update.md                  # /jira-update skill definition
│   │   ├── issue-plan.md                   # /issue-plan skill definition
│   │   ├── issue-track.md                  # /issue-track skill definition
│   │   └── issue-complete.md              # /issue-complete skill definition
│   ├── hooks/
│   │   ├── validate-psdd-action.js         # Pre-operation validation (diary)
│   │   ├── validate-pskd-action.js         # Pre-operation validation (knowledge)
│   │   ├── log-psdd-action.js              # Post-operation logging (diary)
│   │   └── log-pskd-action.js              # Post-operation logging (knowledge)
│   └── settings.local.json                 # Claude Code project settings
├── Embranch/
│   └── Embranch.exe                        # Embranch MCP server executable
├── jira-manage/
│   ├── SKILL.md                            # Jira skill reference documentation
│   ├── references/
│   │   ├── cli-ref.md                      # jira-cli command reference
│   │   └── project-config-template.md      # Template for .jira-config.md
│   └── scripts/
│       ├── setup-token.ps1                 # Windows setup (PowerShell)
│       ├── setup-token.sh                  # macOS/Linux setup (bash)
│       ├── rotate-token.ps1                # Windows token rotation
│       ├── rotate-token.sh                 # macOS/Linux token rotation
│       ├── jira-w.cmd                      # Windows wrapper (reference copy)
│       ├── jira-w                          # macOS/Linux wrapper (reference copy)
│       ├── post-commit-jira.cmd            # Git post-commit hook (Windows)
│       └── post-commit-jira.sh             # Git post-commit hook (macOS/Linux)
├── issue-manage/
│   ├── SKILL.md                            # Issue management skill documentation
│   └── templates/
│       ├── assignment-plan.md              # Template for assignment/task plans
│       ├── research-plan.md                # Template for research plans
│       ├── new-issues-log.md               # Template for tracking discovered issues
│       └── completion-report.md            # Template for completion reports
├── mcpdata/                                # Runtime data (gitignored, except manifests)
│   ├── PSDD/                               # Dev diary database
│   │   └── .embranch/state.json            # Diary state manifest (tracked in git)
│   └── PSKD/                               # Knowledge database
│       └── .embranch/state.json            # Knowledge state manifest (tracked in git)
├── .mcp.json                               # MCP server configuration (psdd + pskd)
├── .jira-config.md                         # Project-specific Jira settings (no credentials)
├── .gitignore
└── README.md
```

---

## Frequently Asked Questions

### General

**Q: Do I need to be a programmer to use this?**
A: No. Once set up, everything is operated through natural-language commands in Claude Code. The setup steps involve running a few scripts in a terminal, but the day-to-day usage is just typing `/devdiary`, `/knowledge`, or `/jira-create` followed by what you want to do.

**Q: Can I use just one or two of the skills, not all three?**
A: Yes. Each skill is independent. If you don't need Jira integration, skip Step 3 of setup entirely. The diary and knowledge agents work without Jira, and vice versa.

**Q: Where is my data stored?**
A: Diary and knowledge data live in the `mcpdata/` folder inside your project. This folder is gitignored (except for small state manifests), so your data stays local. Jira data lives in your Jira Cloud instance -- the skill just reads and writes to it via the API.

**Q: Is my data backed up?**
A: The Embranch databases use Dolt (version-controlled storage), so every change is tracked with full history. You can push to a DoltHub remote for cloud backup. Jira data is stored in Jira Cloud itself.

### Dev Diary & Knowledge

**Q: What is the difference between the Dev Diary and the Knowledge Base?**
A: The **Dev Diary** is issue-specific -- it tracks what happened during work on a particular issue (plans, actions, bugs, challenges). The **Knowledge Base** is cross-project -- it stores reusable learnings about tools, workflows, and techniques that apply beyond a single issue. Learnings from the diary can be "offloaded" to the knowledge base.

**Q: I see errors mentioning "Embranch" or "Dolt" when Claude Code starts. What do I do?**
A: This usually means Dolt is not installed or not at the expected path. Check that `dolt --version` works in your terminal. If Dolt is installed elsewhere, update the `DOLT_EXECUTABLE_PATH` in `.mcp.json`.

**Q: The agent says "collection not found". What happened?**
A: Collections are created automatically on first use. If this is a fresh clone, just run a command like `/devdiary ASSIGNMENT: Search` and the agent will create the missing collections. If the database was corrupted, you can reinitialize from the Dolt history.

**Q: My commit to the database failed with a "SQL parse error". Why?**
A: Dolt's SQL parser can choke on certain characters in document content, notably backslashes before quotes (like Windows paths ending in `\`), backticks, or em-dashes. If this happens, the agent will need to sanitize the content (remove trailing backslashes, replace special characters) and retry.

### Jira

**Q: I get "401 Unauthorized" when running Jira commands. What do I do?**
A: Your API token has probably expired. Generate a new one at [id.atlassian.com](https://id.atlassian.com/manage-profile/security/api-tokens), then run the rotation script:
- **Windows:** `.\jira-manage\scripts\rotate-token.ps1`
- **macOS/Linux:** `./jira-manage/scripts/rotate-token.sh`

The script replaces the old token, tests connectivity, and offers to roll back if the new token doesn't work.

**Q: I get "token file not found". What do I do?**
A: The one-time setup hasn't been completed. Run the setup script (Step 3 above). This stores your token and installs the wrapper.

**Q: I get "Component name not valid" when creating an issue. What do I do?**
A: Component names are case-sensitive and must match exactly what's configured in Jira. The agent will automatically look up valid components for you. You can also check them manually with `jira-w --components ELOM` (replace ELOM with your project key).

**Q: Can the Jira skill accidentally expose my API token?**
A: No. The `jira-w` wrapper reads the token from a secure file, injects it into the environment only for the `jira` child process, and never returns it in output. The agent instructions explicitly forbid reading credential files or echoing tokens. Validation hooks add an extra layer of safety.

**Q: I want to use this with a different Jira project. How?**
A: Edit `.jira-config.md` in the project root. Change the project key, components, and conventions to match your project. No code changes needed.

**Q: Does `jira-w` work on macOS and Linux too?**
A: Yes. The `scripts/` folder contains both `.cmd` (Windows) and shell script (macOS/Linux) versions of the wrapper and setup scripts. The setup script installs the correct version for your platform.

### Token Security

**Q: Where exactly is my Jira token stored?**
A: In a per-user file outside your project:
- **Windows:** `%APPDATA%\jira-skill\token` with permissions restricted to your user account
- **macOS/Linux:** `~/.config/jira-skill/token` with `chmod 600` (owner read/write only)

It is never stored in the project folder, never committed to git, and never shown in Claude Code output.

**Q: How do I rotate my token?**
A: Run the rotation script for your platform. It replaces the token, tests connectivity, and offers rollback if the new token fails. See the "401 Unauthorized" answer above.
