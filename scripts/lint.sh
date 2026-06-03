#!/usr/bin/env bash
# Lint the agent directory for structural and best-practice issues.
# Usage: ./scripts/lint.sh [agent_dir]
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

TARGET="${1:-$AGENT_DIR}"
log "Linting agent at: $TARGET"
cxas lint --app-dir "$TARGET"
log "Lint passed."
