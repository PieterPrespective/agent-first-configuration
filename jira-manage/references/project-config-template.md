# Project Jira Configuration Template

Copy this file to `.jira-config.md` at your project root and fill in the values.
This file is read by the Jira skill to know which projects, components, and conventions apply.
This file contains NO credentials — it is safe to commit to version control.

---

## Projects

| Key | Name | Default Issue Type |
|-----|------|--------------------|
| PROJ | My Project | Task |

## Valid Components (per project)

### PROJ

Components must match exactly (case-sensitive). The component field is **required** for
all issues to support subsidy logging.

| Component | Description |
|-----------|-------------|
| Backend | Server-side code, APIs, databases |
| Frontend | Client-side code, UI components |
| DevOps | CI/CD, infrastructure, deployment |
| Documentation | Docs, READMEs, wikis |

## Issue Type Conventions

| Type | When to use |
|------|-------------|
| Task | General development work |
| Bug | Defect in existing functionality |
| Story | User-facing feature |
| Sub-task | Breakdown of a parent Task/Story (always requires parent) |

## Subtask Conventions

- Every Task or Story with estimated effort > 4h should be broken into Sub-tasks
- Sub-tasks inherit the parent's component unless explicitly overridden
- Sub-task summaries: prefix with work type — "Test: ...", "Implement: ...", "Review: ..."

## Description Template

When creating issues, use this structure:

```
## Context
<Why this work is needed>

## Acceptance Criteria
- [ ] <Criterion 1>
- [ ] <Criterion 2>

## Technical Notes
<Implementation hints, relevant files, dependencies>
```

## Labels (optional, common)

- `tech-debt` — Refactoring, cleanup
- `spike` — Research/investigation
- `blocked` — Waiting on external dependency
