# Update Jira Issue

Update an existing Jira issue's description, add a comment, change fields, or transition status.

## Instructions

Use the `jira` subagent to update the Jira issue based on: $ARGUMENTS

Steps:
1. Dispatch to the `jira` subagent
2. Parse whether the user wants to: update description, add comment, change component/priority, or transition status
3. Execute the appropriate `jira-w` CLI command
4. Return a confirmation with the issue key and what changed

If no issue key is provided, ask for one.
