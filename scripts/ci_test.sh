#!/usr/bin/env bash
# Run the CI test lifecycle against an EPHEMERAL copy of the agent:
#   1. lint the agent directory
#   2. `cxas ci-test` -> imports a temp app, runs tool tests + any evaluations
#
# The temp app is named with a stable display name so re-runs update it in
# place; `pr-cleanup.yml` (or `cxas delete`) removes it when the PR closes.
#
# Usage: ./scripts/ci_test.sh <env> "<display-name>"
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ENVIRONMENT="${1:?usage: ci_test.sh <env> [display-name]}"
DISPLAY_NAME="${2:-[CI] local $(date -u +%Y%m%dT%H%M%SZ)}"

load_env "$ENVIRONMENT"
require_vars PROJECT_ID LOCATION

log "Linting before CI test..."
cxas lint --app-dir "$AGENT_DIR"

log "Running CI test lifecycle as temp agent: '$DISPLAY_NAME'"
cxas ci-test \
  --app-dir "$AGENT_DIR" \
  --project-id "$PROJECT_ID" \
  --location "$LOCATION" \
  --display-name "$DISPLAY_NAME"

log "CI test lifecycle passed."
