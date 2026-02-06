# Issue Management Skill — Plan (ELOM-19)

## Goal

Create an issue management skill for Claude Code that handles the lifecycle of development activities: planning new assignments/research, tracking issues discovered during work, and reporting on activity completion. The skill integrates with the existing Jira skill (`jira-manage`) and Dev Diary system (`psdd`).

---

## Architecture Overview

```
┌──────────────────────────────────────────────────────────────┐
│  Developer's Claude Code session (main agent)                 │
│                                                               │
│  "Plan an assignment for auth refactor"                       │
│         │                                                     │
│         ▼                                                     │
│  ┌─────────────────────────────────────────┐                  │
│  │  /issue-plan slash command               │                  │
│  │         │                                │                  │
│  │         ▼                                │                  │
│  │  Subagent: issue-planner                 │                  │
│  │  (own context, Sonnet model)             │                  │
│  │                                          │                  │
│  │  Reads: SKILL.md, BasePrompt.md,         │                  │
│  │         .jira-config.md                  │                  │
│  │  Creates: Prompts/{issueID}/*.md         │                  │
│  │  Uses: jira-w (create/view issues)       │                  │
│  │  Uses: git (read-only: branch, commit)   │                  │
│  │         │                                │                  │
│  │         ▼                                │                  │
│  │  Returns: issueID + plan summary         │                  │
│  └─────────────────────────────────────────┘                  │
│         │                                                     │
│         ▼                                                     │
│  Main agent logs plan to Dev Diary (/devdiary)                │
│  Main agent begins work using IssueID                         │
│                                                               │
│  During work:                                                 │
│    /issue-track → main agent inline + existing /jira-create   │
│                                                               │
│  On completion:                                               │
│    /issue-complete → main agent inline + existing /jira-update│
└──────────────────────────────────────────────────────────────┘
```

### Design Decisions

1. **Subagent for plan creation only** — Plan creation is interactive and heavyweight (Jira API calls, user choices, multi-file generation). Issue tracking and completion are lightweight and need the main agent's session context (current issueID, git state, diary history).

2. **Reuses existing Jira skill** — The `/issue-track` and `/issue-complete` commands dispatch Jira operations to the existing `jira` subagent. No duplicated Jira logic.

3. **Templates for consistency** — Reusable templates ensure plans, issue logs, and completion reports follow a consistent structure across all activities.

4. **BasePrompt.md integration** — New workflow steps guide the main agent on when and how to invoke the skill, fitting into the existing diary/knowledge flow.

5. **No git write operations** — Git commits and pushes remain the main agent's responsibility (per existing BasePrompt convention). The skill reads git state (branch, commit) but never modifies it.

### Responsibility Boundaries

| Concern | Who Handles |
|---------|-------------|
| Plan document creation | Issue Planner subagent |
| Jira issue creation for new activities | Issue Planner subagent (via jira-w) |
| Issue tracking during work (Jira) | Main agent via existing `/jira-create` skill |
| Issue tracking during work (custom) | Main agent inline (Write to `new_issues.md`) |
| Activity completion reporting | Main agent inline (follows `/issue-complete` instructions) |
| Dev Diary entries | Main agent via existing `/devdiary` skill |
| Git operations | Main agent (existing, unchanged) |
| Jira transitions on completion | Main agent via existing `/jira-update` skill |

---

## Phases

### Phase 1 — Skill Core

Create the skill directory, subagent definition, slash commands, and templates.

**Files to create:**

```
issue-manage/
├── SKILL.md                          # Core instructions for the issue planner
└── templates/
    ├── assignment-plan.md            # Template for assignment/task plans
    ├── research-plan.md              # Template for research plans
    ├── new-issues-log.md             # Template for tracking discovered issues
    └── completion-report.md          # Template for completion reports

.claude/
├── agents/
│   └── issue-planner.md              # Subagent definition
└── commands/
    ├── issue-plan.md                 # /issue-plan slash command
    ├── issue-track.md                # /issue-track slash command
    └── issue-complete.md             # /issue-complete slash command
```

All file contents are in `01-IMPLEMENTATION-issue-management-skill.md`.

### Phase 2 — BasePrompt.md Integration

Update the existing workflow in `Prompts/BasePrompt.md` to reference the issue management skill at key points. These are **additions** to the existing flow, not replacements.

**Before Starting Work** (new step 0.5, before checking knowledge agent):

> **Create Activity Plan** (for new activities):
> - `/issue-plan {rough description or path to outline .md file}`
> - This creates the issueID (Jira or custom) and plan documents in `Prompts/{issueID}/`
> - After this, the IssueID is set for the session
> - Skip if resuming work on an existing issue (set IssueID manually)

**During Work** (new step 8.5, after logging learnings):

> **Track discovered issues:**
> - When you discover an issue not directly related to current work:
> - `/issue-track {description of the issue}`
> - This creates a Jira task (for Jira issues) or logs to `Prompts/{issueID}/new_issues.md` (for custom issues)

**When Completing Work** (new step 10.5, between final work summary and offloading learnings):

> **Complete activity and generate report:**
> - `/issue-complete {issueID}`
> - Creates a completion report, lists new issues, and optionally transitions the Jira issue

### Phase 3 — Permissions

Add recommended permissions to `.claude/settings.local.json` for the git read-only commands the issue planner subagent uses:

```json
"Bash(git log *)",
"Bash(git branch *)",
"Bash(git rev-parse *)"
```

These are read-only operations. The user will be prompted for approval if not pre-allowed.

### Phase 4 — Testing

| # | Test | Expected | Validates |
|---|------|----------|-----------|
| T1 | `/issue-plan` with rough text, new Jira issue | Plan created in `Prompts/{key}/`, Jira issue exists | Plan creation + Jira |
| T2 | `/issue-plan` with .md file path, existing Jira key | Plan derived from file, folder created | File input + existing issue |
| T3 | `/issue-plan` with custom ID | Plan created in `Prompts/{customID}/` | Custom ID path |
| T4 | `/issue-track` during Jira work | New Jira task created in same project with context | Issue tracking (Jira) |
| T5 | `/issue-track` during custom work | Entry appended to `new_issues.md` | Issue tracking (custom) |
| T6 | `/issue-complete` on Jira issue | Completion report, Jira comment, summary of new issues | Completion (Jira) |
| T7 | `/issue-complete` on custom issue | Completion report in folder, summary | Completion (custom) |
| T8 | BasePrompt.md not found | Clear error message, agent stops | Error handling |
| T9 | Component multi-select during plan | Components listed from API, user selects multiple | Jira integration |
| T10 | `Prompts/{issueID}/` already exists | Warning to user, ask whether to continue | Resume detection |
| T11 | Main context after `/issue-plan` | Context not inflated by subagent operations | Isolation |

#### Testing Procedure

```
1. Start Claude Code in the project directory
2. /issue-plan "Create a logging utility for the auth module" → T1
   - Verify folder exists, plan .md is well-structured, Jira issue was created
3. /issue-plan path/to/existing-outline.md → T2 (with existing Jira key)
4. /issue-plan "Research caching strategies" (use custom ID "SPIKE-001") → T3
5. During active work session, /issue-track "Config parser doesn't handle unicode" → T4 or T5
6. /issue-complete ELOM-{key from T1} → T6
   - Verify completion report exists, Jira comment added
7. /issue-complete SPIKE-001 → T7
8. Rename BasePrompt.md temporarily, /issue-plan "test" → T8 (restore after)
9. During T1, verify component selection shows multiple options → T9
10. Re-run /issue-plan for the same issueID from T1 → T10
11. Check /cost after T1 → T11
```

### Phase 5 — Iteration

After initial testing:

1. **Tune templates** based on actual usage — add/remove sections as patterns emerge
2. **Add activity types** if needed (spike, bug investigation, review)
3. **Auto-detect issueID format** — if user provides a string matching `[A-Z]+-\d+`, treat as Jira; otherwise custom
4. **Link related issues** — in completion reports, cross-reference new issues with the original plan
5. **Consider Haiku model** for `/issue-track` (lightweight operation) if subagent model becomes configurable per-command

---

## Critical Self-Review

### Should the responsibility vertical be wider?

**Specifically: should this agent own git commits and pushes?**

**No.** Reasons:

1. **Existing convention** — `BasePrompt.md` explicitly assigns version control to the main agent. The entire diary/knowledge commit workflow depends on this. Changing it would require reworking the full workflow, not just adding a skill.

2. **Risk management** — `git push` is irreversible in practice. The main agent (which the user directly interacts with) should retain control over publishing code. A subagent operating autonomously on git is a footgun.

3. **Separation of concerns** — Issue management is about *what* to work on and *tracking* progress. Version control is about *preserving* work. Mixing them creates a god-agent that's harder to reason about and debug.

4. **Context requirements** — Good commit messages require seeing the full development session. A subagent with isolated context would produce worse commit messages than the main agent which has the complete history.

**However**, the completion reporting SHOULD surface git info (branch, commit hash, suggested commit message) that the main agent can use. The skill provides the data; the main agent acts on it.

### Should it be split into several agents?

**No — keep one skill with three operations, using a hybrid subagent/inline approach.**

**Arguments for keeping together:**
- All three operations share the same conceptual context (issueID, project config, `Prompts/` folder structure)
- They represent phases of one activity lifecycle — splitting them means redundant context loading and duplicated configuration
- No single operation is complex enough to warrant its own skill directory

**Arguments for the hybrid approach (subagent for planning, inline for tracking/completion):**
- Plan creation is heavyweight and interactive (Jira API, component selection, multi-file generation) — benefits from isolated context
- Issue tracking during work must be **fast** and needs the current session context — subagent overhead is wasteful and would lose the "what I was just doing" context
- Completion needs git context and diary history — a subagent can't access these efficiently without the main agent forwarding them

**If any split becomes necessary later:**
- Plan creation would be the first extraction candidate (most complex, already a subagent)
- Tracking and completion should stay as main-agent inline instructions — they're simple enough and benefit from direct context access

### What about Dev Diary integration?

The current design has the main agent handle diary entries using the existing `/devdiary` skill *after* the issue planner returns. An alternative would be to have the issue planner create diary entries directly via `psdd` MCP tools.

**Recommendation: Keep diary operations in the main agent.** Reasons:
- The Dev Diary Agent has validation hooks that enforce metadata (`issue_id`, `entry_type` required)
- The main agent already knows the diary workflow from `BasePrompt.md`
- Duplicating diary logic in the issue planner creates maintenance burden
- The issue planner returns a plan summary that the main agent can forward to `/devdiary` verbatim

### What's missing from this plan?

1. **No automatic branch creation** — The skill doesn't create git branches for new activities. This could be a natural extension (create `feature/{issueID}` branch), but it's a git write operation and belongs with the main agent.

2. **No time tracking** — Jira time logging isn't covered. Could be added to `/issue-complete` if needed.

3. **No sprint/board awareness** — The skill doesn't know about sprints or kanban boards. This keeps it simple but limits automation for sprint-based workflows.

4. **No inter-issue dependency tracking** — New issues are created independently. A future enhancement could link "blocks/blocked-by" relationships in Jira.

---

## File Manifest

| File | Purpose | Phase |
|------|---------|-------|
| `issue-manage/SKILL.md` | Core skill instructions for the subagent | 1 |
| `issue-manage/templates/assignment-plan.md` | Assignment plan template | 1 |
| `issue-manage/templates/research-plan.md` | Research plan template | 1 |
| `issue-manage/templates/new-issues-log.md` | Issue tracking template | 1 |
| `issue-manage/templates/completion-report.md` | Completion report template | 1 |
| `.claude/agents/issue-planner.md` | Subagent definition | 1 |
| `.claude/commands/issue-plan.md` | `/issue-plan` slash command | 1 |
| `.claude/commands/issue-track.md` | `/issue-track` slash command | 1 |
| `.claude/commands/issue-complete.md` | `/issue-complete` slash command | 1 |
| `Prompts/BasePrompt.md` | Updated workflow (additions, not replacements) | 2 |
| `.claude/settings.local.json` | Add git read-only permissions | 3 |

All file contents are in `01-IMPLEMENTATION-issue-management-skill.md`.
