# Create Jira Issue

Create a new Jira issue or subtask based on the current development context.

## Instructions

Use the `jira` subagent to create a Jira issue with the following details from the user's input: $ARGUMENTS

Steps:
1. Dispatch to the `jira` subagent
2. The subagent reads `.jira-config.md` for project keys and valid components
3. The subagent creates the issue with `jira-w issue create`
4. Return the issue key and a one-line confirmation

If the user provides a parent issue key, create a Sub-task instead.
If the user does not specify a component, ask them to choose from the valid list.
If the user does not specify a description, generate one from the development context using the template in project config.
