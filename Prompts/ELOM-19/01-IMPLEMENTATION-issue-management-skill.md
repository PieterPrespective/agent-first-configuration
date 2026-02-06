# Issue Management Skill — Implementation Files (ELOM-19)

This document contains the complete contents of every file to create. Each section is a file
with its target path relative to the project root. Create files in the order listed.

---

## 1. Skill: `issue-manage/SKILL.md`

```markdown
---
name: issue-manage
description: >
  Plan and manage development activities — create structured assignment or research plans,
  track issues discovered during work, and report on activity completion. Integrates with
  Jira for issue tracking and the project's Prompts/ folder for plan documents.
  Triggers on: "plan an assignment", "plan research", "new activity", "track issue",
  "complete activity", "issue plan", "research plan".
---

# Issue Management Skill

Manage the lifecycle of development activities: plan creation, issue tracking, and
completion reporting.

## Before Any Operation

1. Read `Prompts/BasePrompt.md` from the project root for project-specific guidelines.
   - **If not found: stop and report this to the user.** Do not proceed without it.
2. Read `.jira-config.md` for Jira project configuration.

## Plan Creation

### Inputs

The user provides one of:
- **Rough text description** of what needs to be done
- **Path to an .md file** containing a more detailed outline

### IssueID Resolution

Every activity needs an issueID. Ask the user which approach to use:

1. **Create new Jira issue**
   - Read project keys from `.jira-config.md`
   - List components via `jira-w --components <KEY>`
   - Let the user choose one or more components
   - Choose issue type (default: Task)
   - Create: `jira-w issue create -t"<Type>" -s"<Summary>" -C"<Component>" -p <KEY> --no-input`
   - The returned issue key becomes the issueID

2. **Use existing Jira issue**
   - User provides a key (e.g., ELOM-123)
   - Verify it exists: `jira-w issue view <KEY> --plain`
   - Use that key as issueID

3. **Custom ID**
   - User provides any string identifier
   - Use as-is for the issueID

### Output

Create `Prompts/{issueID}/` and populate with plan documents:

- **Assignment**: Use `templates/assignment-plan.md` as structure
  - Output file: `Prompts/{issueID}/00-PLAN-{slug}.md`
- **Research**: Use `templates/research-plan.md` as structure
  - Output file: `Prompts/{issueID}/00-RESEARCH-{slug}.md`

The slug should be kebab-case, max 4 words, derived from the activity title.

Also initialize `Prompts/{issueID}/new_issues.md` from `templates/new-issues-log.md`.

### Return to Main Agent

After creating the plan, return:
- The issueID
- Activity type (assignment/research)
- Plan file path(s)
- Brief summary of the plan

The main agent handles diary entries and git operations.

## Issue Tracking (reference — executed by main agent)

During work, the main agent uses `/issue-track` to record newly discovered issues.
See the slash command definition for details. This skill does not handle tracking
directly — the main agent follows the command instructions inline.

## Activity Completion (reference — executed by main agent)

On completion, the main agent uses `/issue-complete` to generate reports.
See the slash command definition for details.

## Platform Notes

- All Jira operations use `jira-w` wrapper (never `jira` directly)
- File paths use the OS-appropriate separator
- Git commands are read-only (branch, log, rev-parse)
```

---

## 2. Template: `issue-manage/templates/assignment-plan.md`

```markdown
# {Activity Title}

**IssueID:** {issueID}
**Type:** Assignment
**Created:** {date}

## Objective

{Clear statement of what needs to be accomplished}

## Context

{Background information, why this work is needed, related issues}

## Scope

### In Scope
- {Item 1}
- {Item 2}

### Out of Scope
- {Item 1}

## Approach

### Phase 1 — {Phase Name}
{Description of approach, key decisions}

### Phase 2 — {Phase Name}
{Description of approach, key decisions}

## Tasks

- [ ] {Task 1}
- [ ] {Task 2}
- [ ] {Task 3}

## Acceptance Criteria

- [ ] {Criterion 1}
- [ ] {Criterion 2}

## Dependencies

| Dependency | Status | Notes |
|------------|--------|-------|
| {Item} | {Pending/Available} | {Notes} |

## Technical Notes

{Implementation hints, relevant files, architecture decisions, known constraints}
```

---

## 3. Template: `issue-manage/templates/research-plan.md`

```markdown
# {Research Title}

**IssueID:** {issueID}
**Type:** Research
**Created:** {date}

## Research Question

{Clear statement of what needs to be understood or investigated}

## Context

{Background, why this research is needed, what triggered it}

## Scope

### Must Answer
- {Question 1}
- {Question 2}

### Nice to Answer
- {Question 1}

### Out of Scope
- {Item 1}

## Methodology

### Sources to Consult
- {Source 1 — documentation, codebase, API, etc.}
- {Source 2}

### Investigation Steps
1. {Step 1}
2. {Step 2}
3. {Step 3}

## Expected Outputs

- {Output 1 — e.g., "Summary document comparing options A and B"}
- {Output 2 — e.g., "Proof of concept in branch feature/poc-xyz"}

## Constraints

- {Time constraint}
- {Resource constraint}

## Success Criteria

- [ ] {Criterion 1 — e.g., "Can clearly recommend one approach with justification"}
- [ ] {Criterion 2}
```

---

## 4. Template: `issue-manage/templates/new-issues-log.md`

```markdown
# New Issues Discovered During {issueID}

Issues discovered during work on **{issueID}**. Each entry includes context for future triaging.

| # | Description | Severity | Git Branch | Git Commit | Jira Key | Date |
|---|-------------|----------|------------|------------|----------|------|

---

<!-- Append new entries below using this format:

### Issue {N}: {Short Description}

- **Discovered:** {date}
- **During:** {issueID} — {what was being done when this was found}
- **Git Branch:** {branch}
- **Git Commit:** {commit hash}
- **Severity:** {Critical / High / Medium / Low}
- **Description:** {Detailed description of the issue}
- **Suggested Action:** {What should be done about it}
- **Jira Key:** {KEY-NNN if created, or "N/A — custom tracked"}

-->
```

---

## 5. Template: `issue-manage/templates/completion-report.md`

```markdown
# Completion Report — {issueID}

**Activity:** {title}
**IssueID:** {issueID}
**Completed:** {date}

## Summary

{Brief summary of what was accomplished}

## Changes Made

| File / Area | Change |
|-------------|--------|
| {path or area} | {what changed} |

## Git Information

- **Branch:** {branch}
- **Final Commit:** {commit hash}
- **Commit Message:** {message}

## New Issues Created During Work

| # | Issue Key / ID | Type | Description |
|---|----------------|------|-------------|
| 1 | {key or id} | {Jira / Custom} | {brief description} |

**Total new issues:** {count}

## Deviations from Plan

{Any deviations from the original plan and why, or "None — plan was followed as written."}

## Learnings

{Key insights discovered during this activity — these should be logged to Dev Diary
with entry_type=learning and offloaded to the Knowledge Agent}

## Next Steps

- {Follow-up action 1}
- {Follow-up action 2}
```

---

## 6. Subagent: `.claude/agents/issue-planner.md`

```markdown
---
name: issue-planner
description: Create structured activity plans (assignments, research) with Jira integration and plan document generation.
model: sonnet
tools:
  - Read
  - Write
  - Glob
  - Bash(jira-w *)
  - Bash(git log *)
  - Bash(git branch *)
  - Bash(git rev-parse *)
  - Bash(mkdir *)
---

You are an activity planning agent. You create structured plans for development
activities (assignments and research) and manage the associated issue tracking setup.

## Startup

1. **Always** read `Prompts/BasePrompt.md` first.
   - If not found: report this to the caller and **stop**. Do not create plans without guidelines.
2. Read `.jira-config.md` for Jira project configuration.
3. Read the relevant template from `issue-manage/templates/` based on activity type.

## Security Rules

1. **Never read credential files.** Do not `cat`, `type`, `head`, `tail`, `less`, `more`,
   `Get-Content`, or otherwise read the contents of any credential file
   (`~/.config/jira-skill/token`, `%APPDATA%\jira-skill\token`,
   `~/.config/.jira/.config.yml`, `%APPDATA%\.jira.yml`).
2. **Never echo credentials.** Do not run `echo $JIRA_API_TOKEN`, `printenv`, `env`,
   `set` (to dump env), or any command that would expose tokens.
3. **Only invoke `jira-w`.** Never invoke `jira` directly.
4. **Git is read-only.** Only use `git log`, `git branch`, `git rev-parse`.
   Never use `git commit`, `git push`, `git checkout`, `git reset`, or any write operation.

## Plan Creation Workflow

1. **Determine activity type** from user input:
   - **Assignment** (default): use `issue-manage/templates/assignment-plan.md`
   - **Research**: use `issue-manage/templates/research-plan.md`

2. **Read user input**:
   - If a file path is provided, read it with the Read tool
   - If rough text is provided, use it directly

3. **Resolve issueID** — ask the user which approach:

   **Option A — Create new Jira issue:**
   a. Get project key (default from `.jira-config.md` Default Project)
   b. List components: `jira-w --components <KEY>`
   c. Present component list to user, allow selecting one or more
   d. Create issue:
      ```
      jira-w issue create -t"Task" -s"<summary>" -C"<component>" -p <KEY> --no-input
      ```
      Use `-C` multiple times for multiple components.
   e. Parse the returned issue key from stdout

   **Option B — Use existing Jira issue:**
   a. User provides key (e.g., ELOM-123)
   b. Verify: `jira-w issue view <KEY> --plain`
   c. Use that key as issueID

   **Option C — Custom ID:**
   a. Accept any string from the user
   b. Use as-is

4. **Create plan folder**: use Bash to run `mkdir -p Prompts/{issueID}`

5. **Generate plan document**:
   - Fill in the template with content derived from user input
   - Expand rough descriptions into structured sections
   - Write to `Prompts/{issueID}/00-PLAN-{slug}.md` or `00-RESEARCH-{slug}.md`
   - Slug: kebab-case, max 4 words (e.g., `auth-module-logging`)

6. **Initialize issue tracking file**:
   - Read `issue-manage/templates/new-issues-log.md`
   - Replace `{issueID}` with the actual issueID
   - Write to `Prompts/{issueID}/new_issues.md`

7. **Capture git context** (for the plan metadata):
   - Branch: `git branch --show-current`
   - Commit: `git rev-parse --short HEAD`

8. **Return summary** to main agent:
   - IssueID
   - Activity type (assignment/research)
   - List of created file paths
   - Brief plan summary (2-3 sentences)
   - If Jira: the issue key, summary, and component(s)

## Error Handling

- If `jira-w --components` fails: fall back to components listed in `.jira-config.md`
- If `jira-w issue create` fails with component error: list valid components and ask again
- If Jira issue view fails: ask user to verify the key
- If BasePrompt.md not found: **stop immediately** and report
- If `Prompts/{issueID}/` already exists: warn the user and ask whether to continue
  (they may be resuming work on an existing activity)
- If auth fails (401): tell caller to regenerate their token externally

## Output Guidelines

- Return a concise summary, not the full plan contents
- Include the issueID prominently so the main agent can use it for diary entries
- List all created files so the user knows what was generated
```

---

## 7. Slash Command: `.claude/commands/issue-plan.md`

```markdown
# Plan Development Activity

Create a structured plan for a new development assignment or research activity.

## Instructions

Use the `issue-planner` subagent to create an activity plan based on: $ARGUMENTS

Steps:
1. Dispatch to the `issue-planner` subagent with the user's input
2. The subagent reads BasePrompt.md and project config
3. The subagent resolves an issueID (new Jira issue, existing issue, or custom ID)
4. The subagent creates plan documents in `Prompts/{issueID}/`
5. After the subagent returns:
   - Set the IssueID for this session to the returned value
   - Create a Dev Diary registry entry:
     `/devdiary ASSIGNMENT: Create Registry Entry\nissue_id: {issueID}\ntitle: {activity title}\nsummary: {plan summary}`
   - Log the plan to the diary:
     `/devdiary ASSIGNMENT: Create Diary Entry\nissue_id: {issueID}\nentry_type: plan\ncontent: {plan summary with file paths}`
   - Inform the user of the issueID and created files

If the user does not specify assignment vs. research, default to assignment.
If the user provides a file path, pass it to the subagent for reading.
```

---

## 8. Slash Command: `.claude/commands/issue-track.md`

```markdown
# Track New Issue

Record a new issue discovered during the current work activity.

## Instructions

Record a newly discovered issue based on: $ARGUMENTS

This command runs inline (no subagent) — follow these steps directly:

### Context Gathering
1. Identify the current issueID from the active session context (or ask the user)
2. Get the current git branch: run `git branch --show-current`
3. Get the current commit: run `git rev-parse --short HEAD`
4. Note today's date

### If current issueID matches a Jira pattern (e.g., ELOM-123):
1. Extract the project key from the issueID (text before the hyphen-number)
2. Use the `jira` subagent to create a new task in that project:
   - Type: Task (or Bug if the issue is a defect)
   - Summary: from the user's description
   - Description:
     ```
     ## Context
     Discovered during work on {issueID}.

     **Git Branch:** {branch}
     **Git Commit:** {commit}

     ## Description
     {user's description of the issue}
     ```
   - Component: same as the current issue if known, otherwise ask
   - Use `--no-input` flag
3. Record the created issue key
4. Append a summary row to `Prompts/{issueID}/new_issues.md` (create from template if missing)
5. Confirm to the user: "Tracked as {NEW-KEY} — logged in new_issues.md"

### If current issueID is a custom ID:
1. Read or create `Prompts/{issueID}/new_issues.md`
   (use `issue-manage/templates/new-issues-log.md` as base if creating new)
2. Append a new detailed entry with:
   - Description from user input
   - Current date, git branch, commit hash
   - Severity (ask user if not specified, default: Medium)
3. Confirm: "Issue logged in Prompts/{issueID}/new_issues.md"

### Dev Diary
After recording, log this event:
- `/devdiary ASSIGNMENT: Create Diary Entry\nissue_id: {issueID}\nentry_type: issue\ncontent: Discovered new issue during work: {brief description}. Tracked as {new issue key or "custom-logged"}.`
```

---

## 9. Slash Command: `.claude/commands/issue-complete.md`

```markdown
# Complete Activity

Mark the current development activity as complete and generate a completion report.

## Instructions

Complete the current activity. Context: $ARGUMENTS

This command runs inline (no subagent) — follow these steps directly:

### 1. Identify Context
- Get the current issueID (from arguments, session context, or ask the user)
- Get git branch: `git branch --show-current`
- Get latest commit: `git log --oneline -1`

### 2. Gather New Issues
- Read `Prompts/{issueID}/new_issues.md` if it exists
- Count how many issues were created during this activity
- If Jira issueID: optionally query `jira-w issue list -q "parent = {issueID}" --plain` for subtasks

### 3. Create Completion Report
- Read `issue-manage/templates/completion-report.md`
- Fill in all template fields with actual data
- Write to `Prompts/{issueID}/completion.md`

### 4. Jira Closure (if Jira issueID)
- Add a completion comment via the `jira` subagent:
  ```
  Activity completed.
  Branch: {branch}
  Commit: {commit}
  New issues created: {count}
  See completion report: Prompts/{issueID}/completion.md
  ```
- Ask the user: "Should I transition {issueID} to Done?"
  - If yes: use `jira` subagent to move the issue

### 5. Report to User
Provide a summary:
- What was completed (activity title and issueID)
- Number of new issues created (list them with keys)
- Git branch and commit
- Completion report file path

### 6. Remind User
After reporting, remind the user to:
- Offload learnings to Knowledge Agent (`/devdiary ASSIGNMENT: Get Learnings for Offload`)
- Commit diary and knowledge databases
- Commit and push code changes (if not already done)
- Log a final work summary to Dev Diary
```

---

## 10. BasePrompt.md Changes

The following sections should be **added** to the existing `Prompts/BasePrompt.md`.
Do not remove or replace existing content.

### Addition 1: New row in Project Variables table

```markdown
| ProjectNamespace | ELOM | Elsa subsidy project; Default namespace for issues in this project |
| IssueID          | {ISSUE-ID}  | Current issue being worked on — set by /issue-plan or manually |
```

*(Update the IssueID row's Notes column to mention `/issue-plan`.)*

### Addition 2: Insert into "Before Starting Work" section

Insert after step 0 (Check Dolt branches) and before step 1 (Check Knowledge Agent):

```markdown
0.5. **Create Activity Plan** (for new activities only — skip if resuming):
   - `/issue-plan {rough description of what needs to be done}`
   - Or: `/issue-plan path/to/outline.md` if a detailed outline exists
   - This resolves an issueID (new Jira issue, existing issue, or custom ID)
   - Creates plan documents in `Prompts/{issueID}/`
   - Sets the IssueID for this session
   - Automatically creates registry entry and plan diary entry
   - **If resuming work:** set IssueID manually and skip to step 1
```

### Addition 3: Insert into "During Work" section

Insert after step 8 (Log learnings):

```markdown
8.5. **Track discovered issues** (when applicable):
    - If you discover an issue not directly related to current work:
    - `/issue-track {description of the issue}`
    - For Jira issues: creates a new task in the same project with context
    - For custom issues: appends to `Prompts/{issueID}/new_issues.md`
    - Automatically logs an `issue` entry to the Dev Diary
```

### Addition 4: Insert into "When Completing Work" section

Insert after step 10 (Log final work summary) and before step 11 (Offload learnings):

```markdown
10.5. **Complete activity and generate report:**
      - `/issue-complete {issueID}`
      - Creates completion report in `Prompts/{issueID}/completion.md`
      - Reports new issues created during work
      - For Jira issues: adds completion comment and optionally transitions to Done
      - Review the report before proceeding to learnings offload
```

---

## 11. Recommended Permission Additions

Add to `.claude/settings.local.json` `permissions.allow` array (merge, do not overwrite):

```json
"Bash(git log *)",
"Bash(git branch *)",
"Bash(git rev-parse *)"
```

These enable the issue planner subagent to read git state without user prompts.

---

## File Creation Order

Execute in this order to allow incremental testing:

```
Phase 1a — Skill core + templates:
  mkdir -p issue-manage/templates
  # Create issue-manage/SKILL.md
  # Create issue-manage/templates/assignment-plan.md
  # Create issue-manage/templates/research-plan.md
  # Create issue-manage/templates/new-issues-log.md
  # Create issue-manage/templates/completion-report.md

Phase 1b — Subagent:
  # Create .claude/agents/issue-planner.md

Phase 1c — Slash commands:
  # Create .claude/commands/issue-plan.md
  # Create .claude/commands/issue-track.md
  # Create .claude/commands/issue-complete.md

Phase 2 — BasePrompt integration:
  # Edit Prompts/BasePrompt.md (additions only, see section 10)

Phase 3 — Permissions:
  # Edit .claude/settings.local.json (merge new entries)

Phase 4 — Testing:
  # Run test matrix from 00-PLAN.md Phase 4
```

---

## Verification Checklist

After creating all files, verify:

- [ ] `issue-manage/SKILL.md` exists and references templates correctly
- [ ] All four templates exist in `issue-manage/templates/`
- [ ] `.claude/agents/issue-planner.md` exists with correct tools list
- [ ] `.claude/commands/issue-plan.md` dispatches to `issue-planner` subagent
- [ ] `.claude/commands/issue-track.md` has inline instructions (no subagent dispatch)
- [ ] `.claude/commands/issue-complete.md` has inline instructions (no subagent dispatch)
- [ ] `Prompts/BasePrompt.md` has new steps 0.5, 8.5, and 10.5
- [ ] `.claude/settings.local.json` has git read-only permissions
- [ ] `/issue-plan "test assignment"` launches the subagent and creates files
- [ ] Created plan follows the template structure
- [ ] `Prompts/{issueID}/new_issues.md` is initialized from template
- [ ] No credential values appear in any created file
