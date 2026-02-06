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
