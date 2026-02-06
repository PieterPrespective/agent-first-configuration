#!/usr/bin/env bash
# rotate-token.sh - Rotate the Jira API token used by jira-w.
#
# Replaces the existing token file with a new token and verifies connectivity.
# The old token is overwritten immediately.
#
# Usage:
#   ./rotate-token.sh              # Interactive - prompts and verifies
#   ./rotate-token.sh --skip-verify  # Replace without connectivity check
#
# Token file: ~/.config/jira-skill/token
# Generate at: https://id.atlassian.com/manage-profile/security/api-tokens

set -euo pipefail

SKIP_VERIFY=false
for arg in "$@"; do
    case "$arg" in
        --skip-verify) SKIP_VERIFY=true ;;
        *)             echo "Unknown option: $arg"; exit 1 ;;
    esac
done

TOKEN_FILE="${HOME}/.config/jira-skill/token"

if [[ ! -f "$TOKEN_FILE" ]]; then
    echo "ERROR: No existing token file at ${TOKEN_FILE}" >&2
    echo "Run setup-token.sh first for initial setup."
    exit 1
fi

echo ""
echo "=== Jira Token Rotation ==="
echo ""
echo "Current token file: ${TOKEN_FILE}"
echo "Generate a new token at:"
echo "  https://id.atlassian.com/manage-profile/security/api-tokens"
echo ""

# Read new token
echo -n "Paste your new Jira API token: "
read -rs NEW_TOKEN
echo ""

if [[ -z "$NEW_TOKEN" ]]; then
    echo "ERROR: Token cannot be empty." >&2
    exit 1
fi

# Back up old token (in memory only, for rollback)
OLD_TOKEN="$(cat "$TOKEN_FILE")"

# Write new token
echo -n "$NEW_TOKEN" > "$TOKEN_FILE"
chmod 600 "$TOKEN_FILE"
echo "Token replaced."

# Verify connectivity
if [[ "$SKIP_VERIFY" == false ]]; then
    echo ""
    echo "Verifying connectivity..."

    if ! command -v jira-w &>/dev/null; then
        echo "WARNING: jira-w not found on PATH. Cannot verify. Token was still replaced."
    else
        if RESULT=$(jira-w issue list -q "project = ELOM ORDER BY created DESC" --plain --no-headers -a1 2>&1); then
            echo "Connectivity verified - token is working."
        else
            echo "ERROR: Verification failed." >&2
            echo "Output: ${RESULT}" >&2
            echo ""
            read -rp "Restore previous token? (Y/n): " ROLLBACK
            if [[ ! "$ROLLBACK" =~ ^[Nn] ]]; then
                echo -n "$OLD_TOKEN" > "$TOKEN_FILE"
                chmod 600 "$TOKEN_FILE"
                echo "Previous token restored."
            else
                echo "New token kept despite verification failure."
            fi
        fi
    fi
fi

# Clear tokens from memory
NEW_TOKEN=""
OLD_TOKEN=""
unset NEW_TOKEN OLD_TOKEN

echo ""
echo "=== Token Rotation Complete ==="
echo ""
