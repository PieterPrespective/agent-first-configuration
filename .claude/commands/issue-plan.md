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
