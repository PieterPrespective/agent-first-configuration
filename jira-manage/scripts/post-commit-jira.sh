#!/usr/bin/env bash
# post-commit-jira.sh - Git post-commit hook that auto-comments on Jira issues.
#
# Parses Jira issue keys (e.g., ELOM-15, PROJ-123) from the commit message
# and adds a comment to each referenced issue with the commit SHA and message.
#
# Installation:
#   cp jira-manage/scripts/post-commit-jira.sh .git/hooks/post-commit
#   chmod +x .git/hooks/post-commit
#
# Or symlink:
#   ln -s ../../jira-manage/scripts/post-commit-jira.sh .git/hooks/post-commit
#
# Requirements:
#   - jira-w on PATH (with valid token)
#   - Only runs if JIRA_HOOK_ENABLED=1 is set (opt-in)
#
# To enable:
#   git config --local jira.hook-enabled true
#
# To disable:
#   git config --local jira.hook-enabled false

# Only run if explicitly enabled
HOOK_ENABLED=$(git config --get jira.hook-enabled 2>/dev/null || echo "false")
if [[ "$HOOK_ENABLED" != "true" ]]; then
    exit 0
fi

# Check jira-w is available
if ! command -v jira-w &>/dev/null; then
    exit 0
fi

# Get commit info
COMMIT_SHA=$(git rev-parse --short HEAD)
COMMIT_MSG=$(git log -1 --format="%s" HEAD)
COMMIT_AUTHOR=$(git log -1 --format="%an" HEAD)
BRANCH=$(git rev-parse --abbrev-ref HEAD)
REPO_NAME=$(basename "$(git rev-parse --show-toplevel)")

# Extract Jira issue keys from commit message (pattern: 2-10 uppercase letters + dash + digits)
ISSUE_KEYS=$(echo "$COMMIT_MSG" | grep -oE '[A-Z]{2,10}-[0-9]+' | sort -u)

if [[ -z "$ISSUE_KEYS" ]]; then
    exit 0
fi

# Comment on each referenced issue
for KEY in $ISSUE_KEYS; do
    COMMENT="Commit ${COMMIT_SHA} on branch ${BRANCH} (${REPO_NAME}) by ${COMMIT_AUTHOR}: ${COMMIT_MSG}"
    jira-w issue comment add "$KEY" -b"$COMMENT" &>/dev/null &
done

# Don't wait for comments to complete - don't slow down the commit
exit 0
