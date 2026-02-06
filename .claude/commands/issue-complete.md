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
