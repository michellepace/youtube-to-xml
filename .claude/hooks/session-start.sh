#!/bin/bash
set -euo pipefail
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0

# Claude only sees stdout, and only on exit 0
exec 3>&1 1>&2
warn() { echo "⚠️ $*" >&3; }
trap 'warn "session-start.sh stopped early at line $LINENO; cloud setup is incomplete"; exit 0' ERR
cd "$CLAUDE_PROJECT_DIR"

# Cloud's uv may be too old, and can't self-update
uv sync \
  || { uv tool install --force uv && hash -r && uv sync; } \
  || warn "uv sync failed: dependencies are missing"
uv run pre-commit install || warn "pre-commit install failed: git hooks are missing"

# Cloud ignores settings.json plugins
settings=.claude/settings.json
jq -r '.extraKnownMarketplaces // {} | .[].source.repo' "$settings" \
  | while read -r repo; do
    claude plugin marketplace add "$repo" --scope project || warn "marketplace not added: $repo"
  done
jq -r '.enabledPlugins // {} | to_entries[] | select(.value == true) | .key' "$settings" \
  | while read -r plugin; do
    claude plugin install "$plugin" --scope project || warn "plugin not installed: $plugin"
    claude plugin update "$plugin" --scope project || warn "plugin not updated: $plugin"
  done
