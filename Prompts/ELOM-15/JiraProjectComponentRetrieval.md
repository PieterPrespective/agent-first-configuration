# JQL can't do DISTINCT on components — here's what works instead

**JQL has no DISTINCT or GROUP BY capability, and it never will.** Atlassian closed the GROUP BY feature request as "Won't Fix" in 2011, and DISTINCT has sat unresolved since 2009 with 251 votes. The fastest path to a distinct component list is a single REST API call — `GET /rest/api/3/project/{key}/components` — which returns every component defined in a project as a flat JSON array. The `ankitpokhrel/jira-cli` tool has no built-in command for listing components, so you'll need `curl` or a similar HTTP client alongside it.

## Components are first-class entities, not just issue metadata

Jira components are **standalone objects with their own unique IDs**, stored independently from issues. They live at the project level and participate in a many-to-many relationship with issues — one issue can have multiple components, and one component can appear on thousands of issues. Internally, Jira tracks these associations in a `nodeassociation` table.

Each component entity carries a rich set of fields: `id`, `name`, `description`, `lead` (full user object), `assigneeType` (one of `PROJECT_DEFAULT`, `COMPONENT_LEAD`, `PROJECT_LEAD`, `UNASSIGNED`), `project`, and `projectId`. On Jira Cloud, components also include an `ari` (Atlassian Resource Identifier) for Compass integration.

When you fetch an issue via the REST API, components appear as **embedded objects** in the `fields.components` array — each containing at minimum `self`, `id`, and `name`. But the components themselves exist whether or not any issue references them. This distinction matters: the project-level components endpoint returns all defined components, including those with zero associated issues.

## JQL's component support is filtering-only, with no aggregation

JQL treats `component` as a filterable field with a limited operator set: `=`, `!=`, `IN`, `NOT IN`, `IS`, and `IS NOT`. You can write queries like:

```jql
component = "Backend"
component in ("Frontend", "API", "Database")
component is EMPTY
component is not EMPTY
project = MYPROJ ORDER BY component ASC
```

The `IN` operator uses **OR logic** — `component in ("A", "B")` matches any issue with at least one of those components, not issues with both. There is one JQL function for components: `componentsLeadByUser()`, which filters issues by the component lead. There is no standalone `componentLead` field.

**What you cannot do in JQL** is return one issue per unique component, get a list of distinct component values, group results, count by component, or perform any aggregation whatsoever. JQL is a filtering language that returns issues — period. The feature request for DISTINCT ([JRASERVER-19443](https://jira.atlassian.com/browse/JRASERVER-19443)) has been in "Gathering Interest" status since October 2009. It is blocked by JRASERVER-19444 (a "SELECT clause" for JQL), which is also unresolved. The GROUP BY request ([JRASERVER-23516](https://jira.atlassian.com/browse/JRA-23516)) was explicitly closed as **Won't Fix** in April 2011.

## The REST API gives you the complete component list in one call

The most direct solution bypasses JQL entirely. Jira's REST API exposes dedicated project component endpoints:

| Endpoint | Pagination | Use case |
|----------|-----------|----------|
| `GET /rest/api/3/project/{key}/components` | Non-paginated (full array) | Small-to-medium projects |
| `GET /rest/api/3/project/{key}/component` | Paginated (`startAt`, `maxResults`) | Large projects with many components |
| `GET /rest/api/3/component/{id}` | N/A | Single component detail |
| `GET /rest/api/3/component/{id}/relatedIssueCounts` | N/A | Issue count per component |

The simplest approach is one `curl` call:

```bash
curl -s \
  -u user@example.com:$JIRA_API_TOKEN \
  -H "Accept: application/json" \
  "https://your-domain.atlassian.net/rest/api/3/project/MYPROJ/components" \
  | jq '.[].name'
```

This returns the **complete, inherently distinct list** of all components in the project. No deduplication needed — each component appears exactly once. For projects with many components, use the paginated singular endpoint (`/component`) with `startAt` and `maxResults` parameters, following `nextPage` URLs until `isLast: true`.

If you need only components that are actually assigned to at least one issue (excluding unused components), you'd instead search issues and extract components programmatically:

```bash
curl -s \
  -u user@example.com:$JIRA_API_TOKEN \
  "https://your-domain.atlassian.net/rest/api/3/search?jql=project=MYPROJ+AND+component+is+not+EMPTY&fields=components&maxResults=100" \
  | jq '[.issues[].fields.components[].name] | unique'
```

## The jira-cli tool can't list components but offers a filtering workaround

The `ankitpokhrel/jira-cli` tool **has no command to list project components**. The `jira project` command only lists projects — there is no `jira project component list` or equivalent subcommand. A raw API command (`jira api`) was proposed in PR #887 (opened August 2025) but remains unmerged as of February 2026.

What jira-cli *does* support is component-based operations on issues:

- **Create with component**: `jira issue create -tBug -s"Title" -CBackend -CFrontend`
- **Filter by component**: `jira issue list -CBackend`
- **Edit components**: `jira issue edit ISSUE-1 --component Backend` (use `-` prefix to remove: `--component -Legacy`)
- **Clone with components**: `jira issue clone ISSUE-1 --component NewComponent`

The `-C` / `--component` flag accepts component **names** (not IDs), and there's no autocomplete — you must already know the exact name. To get that list, your best bet is a companion `curl` call using the same API token that jira-cli uses. You can chain the two tools in a shell script:

```bash
# Step 1: Get component names via REST API
COMPONENTS=$(curl -s \
  -u user@example.com:$JIRA_API_TOKEN \
  "https://your-domain.atlassian.net/rest/api/3/project/MYPROJ/components" \
  | jq -r '.[].name')

echo "$COMPONENTS"

# Step 2: Use jira-cli to list issues for a specific component
jira issue list -C"Backend" --plain
```

## Approximate workarounds within Jira's native UI

For users who prefer staying within Jira's interface rather than using the REST API, several partial workarounds exist:

- **Issue Statistics gadget**: Add this to a Jira dashboard, point it at a JQL filter like `project = MYPROJ`, and configure it to group by Component. It displays a distinct component list with issue counts — the closest native equivalent to a DISTINCT query.
- **ORDER BY component**: Running `project = MYPROJ AND component is not EMPTY ORDER BY component ASC` groups issues visually by component, making it easier to scan for unique values. But it still returns every matching issue.
- **CSV export and deduplicate**: Export JQL results to CSV, then use a spreadsheet's `UNIQUE()` function or "Remove Duplicates" feature to extract distinct component names.
- **Third-party plugins**: Tools like "SQL for Jira" (Server/DC) or "Ask Jira" (Cloud) add real SQL capabilities including `SELECT DISTINCT component` syntax. These require marketplace purchases.

## Conclusion

The fundamental answer to the user's core question is clear: **JQL cannot produce distinct results of any kind**, and this is by design. Atlassian built JQL as an issue-filtering language, not a reporting or aggregation tool. For a distinct component list, the REST API's `/rest/api/3/project/{key}/components` endpoint is purpose-built and returns the answer in a single call. The `ankitpokhrel/jira-cli` tool lacks native component listing but pairs well with `curl` for this specific task. The most practical workflow is to use the REST API for component discovery and jira-cli for subsequent issue operations that reference those components by name.