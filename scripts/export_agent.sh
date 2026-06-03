#!/usr/bin/env bash
# Export (pull) the live agent from an environment into ./agent so it can be
# committed as the source of truth. Run this from your AUTHORING env (usually
# dev) after building the agent in the CX Agent Studio console.
#
# Usage: ./scripts/export_agent.sh <env>
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"

ENVIRONMENT="${1:?usage: export_agent.sh <env>}"
load_env "$ENVIRONMENT"
require_vars APP_ID

log "Pulling $APP_ID into $AGENT_DIR (overwriting stale resources)..."
cxas pull "$APP_ID" --target-dir "$REPO_ROOT/.export-tmp" --overwrite

# `cxas pull` writes a single top-level wrapper dir (the app display name).
# Re-home its contents into ./agent so the repo layout stays stable.
wrapper="$(find "$REPO_ROOT/.export-tmp" -mindepth 1 -maxdepth 1 -type d | head -n1)"
if [ -n "$wrapper" ]; then
  rm -rf "$AGENT_DIR"
  mkdir -p "$AGENT_DIR"
  cp -R "$wrapper"/. "$AGENT_DIR"/
  rm -rf "$REPO_ROOT/.export-tmp"
  log "Exported agent into $AGENT_DIR. Review the diff and commit."
else
  err "Export produced no app directory under .export-tmp"
  exit 1
fi
