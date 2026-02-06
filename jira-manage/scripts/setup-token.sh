#!/usr/bin/env bash
# setup-token.sh - One-time setup for the Jira CLI skill.
#
# Performs:
#   1. Store Jira API token securely (~/.config/jira-skill/token, chmod 600)
#   2. Install jira-w wrapper to ~/.local/bin/ (global, on PATH)
#   3. Optionally run 'jira init' to configure jira-cli connection
#
# The wrapper (jira-w) is project-agnostic - it only handles auth.
# Each project provides its own .jira-config.md for project-specific settings.
#
# Usage:
#   ./setup-token.sh              # Interactive - full setup
#   ./setup-token.sh --skip-init  # Skip jira init
#   ./setup-token.sh --skip-wrapper  # Token only, no wrapper install
#
# Generate token at: https://id.atlassian.com/manage-profile/security/api-tokens

set -euo pipefail

SKIP_INIT=false
SKIP_WRAPPER=false
for arg in "$@"; do
    case "$arg" in
        --skip-init)    SKIP_INIT=true ;;
        --skip-wrapper) SKIP_WRAPPER=true ;;
        *)              echo "Unknown option: $arg"; exit 1 ;;
    esac
done

TOKEN_DIR="${HOME}/.config/jira-skill"
TOKEN_FILE="${TOKEN_DIR}/token"
WRAPPER_DIR="${HOME}/.local/bin"
WRAPPER_FILE="${WRAPPER_DIR}/jira-w"

# Resolve the reference wrapper bundled with this project
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_WRAPPER="${SCRIPT_DIR}/jira-w"

echo ""
echo "=== Jira CLI Skill - One-Time Setup ==="
echo ""
echo "This script performs the following:"
echo "  1. Store your Jira API token securely"
echo "  2. Install the jira-w wrapper to ~/.local/bin/"
echo "  3. Optionally run 'jira init' to configure connection"
echo ""
echo "Generate a token at:"
echo "  https://id.atlassian.com/manage-profile/security/api-tokens"
echo ""

# -- Step 1: Token -------------------------------------------------------------

echo "--- Step 1: API Token ---"
TOKEN=""

if [[ -f "$TOKEN_FILE" ]]; then
    echo "A token file already exists at: ${TOKEN_FILE}"
    read -rp "Overwrite? (y/N): " OVERWRITE
    if [[ ! "$OVERWRITE" =~ ^[Yy] ]]; then
        echo "Keeping existing token."
        TOKEN="$(cat "$TOKEN_FILE")"
    fi
fi

if [[ -z "$TOKEN" ]]; then
    echo -n "Paste your Jira API token: "
    read -rs TOKEN
    echo ""

    if [[ -z "$TOKEN" ]]; then
        echo "ERROR: Token cannot be empty." >&2
        exit 1
    fi

    # Create directory
    if [[ ! -d "$TOKEN_DIR" ]]; then
        mkdir -p "$TOKEN_DIR"
        echo "Created directory: ${TOKEN_DIR}"
    fi

    # Write token (no trailing newline)
    echo -n "$TOKEN" > "$TOKEN_FILE"
    echo "Token written to: ${TOKEN_FILE}"

    # Set restrictive permissions
    chmod 600 "$TOKEN_FILE"
    echo "Permissions set: 600 (owner read/write only)"

    echo ""
    echo "Verifying permissions:"
    ls -la "$TOKEN_FILE"
fi

echo ""

# -- Step 2: Wrapper Install ----------------------------------------------------

if [[ "$SKIP_WRAPPER" == false ]]; then
    echo "--- Step 2: Wrapper Install ---"

    # Create wrapper directory
    if [[ ! -d "$WRAPPER_DIR" ]]; then
        mkdir -p "$WRAPPER_DIR"
        echo "Created directory: ${WRAPPER_DIR}"
    fi

    # Copy or update wrapper
    INSTALL_WRAPPER=true
    if [[ -f "$WRAPPER_FILE" ]]; then
        EXISTING_HASH=$(sha256sum "$WRAPPER_FILE" 2>/dev/null | cut -d' ' -f1 || shasum -a 256 "$WRAPPER_FILE" | cut -d' ' -f1)
        SOURCE_HASH=$(sha256sum "$SOURCE_WRAPPER" 2>/dev/null | cut -d' ' -f1 || shasum -a 256 "$SOURCE_WRAPPER" | cut -d' ' -f1)
        if [[ "$EXISTING_HASH" == "$SOURCE_HASH" ]]; then
            echo "jira-w already installed and up to date."
            INSTALL_WRAPPER=false
        else
            echo "jira-w exists but differs from source - updating."
        fi
    fi

    if [[ "$INSTALL_WRAPPER" == true ]]; then
        if [[ ! -f "$SOURCE_WRAPPER" ]]; then
            echo "ERROR: Reference wrapper not found at: ${SOURCE_WRAPPER}" >&2
            echo "Expected jira-w alongside this setup script." >&2
            exit 1
        fi
        cp "$SOURCE_WRAPPER" "$WRAPPER_FILE"
        chmod +x "$WRAPPER_FILE"
        echo "Installed: ${WRAPPER_FILE}"
    fi

    # Check PATH
    echo ""
    echo "--- Step 3: PATH Check ---"
    if echo "$PATH" | tr ':' '\n' | grep -qx "$WRAPPER_DIR"; then
        echo "PATH already contains: ${WRAPPER_DIR}"
    else
        echo "WARNING: ${WRAPPER_DIR} is not in your PATH." >&2
        echo ""
        echo "Add it by appending to your shell profile:"

        SHELL_NAME="$(basename "$SHELL")"
        case "$SHELL_NAME" in
            zsh)  echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.zshrc" ;;
            bash) echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.bashrc" ;;
            *)    echo "  echo 'export PATH=\"\$HOME/.local/bin:\$PATH\"' >> ~/.profile" ;;
        esac
        echo ""
        echo "Then restart your terminal or run: source ~/.${SHELL_NAME}rc"
    fi

    # Verify wrapper is reachable
    if command -v jira-w &>/dev/null; then
        echo "Verified: jira-w resolves to $(command -v jira-w)"
    else
        echo "WARNING: jira-w not found on PATH. Add ~/.local/bin to PATH first."
    fi

    echo ""
fi

# -- Step 3/4: jira init -------------------------------------------------------

SHOULD_INIT=false
if [[ "$SKIP_INIT" == false ]]; then
    echo "--- Step 4: jira init ---"
    read -rp "Run 'jira init' now to configure jira-cli? (Y/n): " RUN_INIT
    if [[ ! "$RUN_INIT" =~ ^[Nn] ]]; then
        SHOULD_INIT=true
    fi
fi

if [[ "$SHOULD_INIT" == true ]]; then
    if ! command -v jira &>/dev/null; then
        echo "ERROR: 'jira' not found in PATH." >&2
        echo "Install: go install github.com/ankitpokhrel/jira-cli/cmd/jira@latest"
        exit 1
    fi

    echo ""
    echo "Starting 'jira init' - answer the prompts below."
    echo "  Server:     https://your-company.atlassian.net"
    echo "  Login type: bearer (for Jira Cloud)"
    echo "  Project:    your default project key (e.g. ELOM)"
    echo ""

    # Inject token only for the jira init child process
    JIRA_API_TOKEN="$TOKEN" jira init
fi

# Clear token from memory
TOKEN=""
unset TOKEN

echo ""
echo "=== Setup Complete ==="
echo ""
echo "What was configured:"
echo "  Token:   ${TOKEN_FILE}"
if [[ "$SKIP_WRAPPER" == false ]]; then
    echo "  Wrapper: ${WRAPPER_FILE}"
fi
echo ""
echo "IMPORTANT: Restart your terminal for PATH changes to take effect."
echo "  The 'jira-w' command will not be available until then."
echo ""
echo "Then test with:"
echo '  jira-w issue list -q "project = ELOM" --plain'
echo ""
