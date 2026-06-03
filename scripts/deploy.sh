#!/usr/bin/env bash
# Deploy the agent to one environment, end to end:
#   1. lint
#   2. `cxas push` to the target App + create an immutable AppVersion
#   3. promote the environment's voice deployment to that new version
#
# Idempotent and safe to re-run. Authentication (ADC / Workload Identity) must
# already be configured in the calling shell or CI job.
#
# Usage: ./scripts/deploy.sh <dev|qa|uat|prod>
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ENVIRONMENT="${1:?usage: deploy.sh <dev|qa|uat|prod>}"
load_env "$ENVIRONMENT"
require_vars PROJECT_ID LOCATION APP_ID VOICE_DEPLOYMENT_ID

REV="$(git_rev)"
DESC="ci-cd ${ENVIRONMENT} rev=${REV} $(date -u +%Y-%m-%dT%H:%M:%SZ)"

# --- 1. Lint -----------------------------------------------------------------
log "[$ENVIRONMENT] Linting agent..."
cxas lint --app-dir "$AGENT_DIR"

# --- 2. Push + version -------------------------------------------------------
log "[$ENVIRONMENT] Pushing agent to $APP_ID and creating a version..."
PUSH_LOG="$(mktemp)"
trap 'rm -f "$PUSH_LOG"' EXIT

cxas push \
  --app-dir "$AGENT_DIR" \
  --to "$APP_ID" \
  --overwrite \
  --create-version \
  --version-description "$DESC" | tee "$PUSH_LOG"

# `cxas push --create-version` prints:
#   "Created app version: <full-resource-name> with display name <...>"
VERSION_NAME="$(sed -n 's/.*Created app version: \([^ ]*\).*/\1/p' "$PUSH_LOG" | head -n1)"
if [ -z "$VERSION_NAME" ]; then
  err "Could not determine the created AppVersion from push output."
  exit 1
fi
log "[$ENVIRONMENT] Created version: $VERSION_NAME"

# --- 3. Promote the voice deployment ----------------------------------------
log "[$ENVIRONMENT] Promoting voice deployment '$VOICE_DEPLOYMENT_ID' to new version..."
python3 "$REPO_ROOT/scripts/promote_deployment.py" \
  --app-name "$APP_ID" \
  --deployment-id "$VOICE_DEPLOYMENT_ID" \
  --version-name "$VERSION_NAME" \
  --display-name "${VOICE_DEPLOYMENT_DISPLAY_NAME:-Voice (Live)}" \
  --channel-type "${CHANNEL_TYPE:-GOOGLE_TELEPHONY_PLATFORM}" \
  --modality "${MODALITY:-VOICE_ONLY}"

log "[$ENVIRONMENT] ✅ Deployment complete (version $VERSION_NAME live on '$VOICE_DEPLOYMENT_ID')."
