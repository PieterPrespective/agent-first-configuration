# Query Jira Issues

Search for Jira issues using natural language or JQL.

## Instructions

Use the `jira-reader` subagent (lightweight, read-only) to search Jira based on: $ARGUMENTS

Steps:
1. Dispatch to the `jira-reader` subagent
2. The subagent translates the natural language query to JQL (or uses raw JQL if provided)
3. Execute `jira-w issue list` with the constructed query
4. Return a compact formatted summary of matching issues (max 15 unless asked for more)

Common query patterns to support:
- "my open issues" → assignee = currentUser() AND status != Done
- "open bugs in PROJECT" → project = PROJECT AND type = Bug AND resolution = Unresolved
- "recent updates" → updated >= -7d ORDER BY updated DESC
- "subtasks of PROJ-123" → parent = PROJ-123
