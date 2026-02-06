# Project Jira Configuration Template

Copy this file to `.jira-config.md` at your project root and fill in the values.
This file is read by the Jira skill to know which projects, components, and conventions apply.
This file contains NO credentials — it is safe to commit to version control.

---

## Projects

List all Jira projects this workspace interacts with. The **first project** in the table
is the default when no project key is specified by the user.

| Key | Name | Default Issue Type | Notes |
|-----|------|--------------------|-------|
| PROJ | My Project | Task | Primary project |
| PROJ2 | Other Project | Bug | Secondary — used for cross-project references |

## Default Project

When the user doesn't specify a project key, use: **PROJ**

## Valid Components (per project)

**Primary source:** `jira-w --components <KEY>` (live from Jira REST API).
These sections serve as a **fallback/cache** when the API is unavailable.

### PROJ

Components must match exactly (case-sensitive).

| Component | Description |
|-----------|-------------|
| Backend | Server-side code, APIs, databases |
| Frontend | Client-side code, UI components |
| DevOps | CI/CD, infrastructure, deployment |
| Documentation | Docs, READMEs, wikis |

### PROJ2

| Component | Description |
|-----------|-------------|
| Core | Core module |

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
