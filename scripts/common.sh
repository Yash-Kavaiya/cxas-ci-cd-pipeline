#!/usr/bin/env bash
# Shared helpers for the CXAS voice-agent CI/CD scripts.
# Source this file; do not execute it directly.

set -euo pipefail

# Repo root, resolved relative to this file regardless of caller CWD.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
AGENT_DIR="${AGENT_DIR:-$REPO_ROOT/agent}"

log()  { printf '\033[1;34m[cxas-cicd]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[cxas-cicd][warn]\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31m[cxas-cicd][error]\033[0m %s\n' "$*" >&2; }

# load_env <dev|qa|uat|prod>
# Sources config/<env>.env. Values already exported in the environment
# (e.g. injected by GitHub Actions) take precedence over the file.
load_env() {
  local env_name="${1:?usage: load_env <env>}"
  local env_file="$REPO_ROOT/config/${env_name}.env"
  [ -f "$env_file" ] || { err "Config not found: $env_file"; exit 1; }
  log "Loading config for '$env_name' from $env_file"
  # shellcheck disable=SC1090
  set -a; . "$env_file"; set +a
}

# require_vars VAR1 VAR2 ...  -- fail if any are empty/unset.
require_vars() {
  local missing=0 v
  for v in "$@"; do
    if [ -z "${!v:-}" ]; then err "Required variable '$v' is not set."; missing=1; fi
  done
  [ "$missing" -eq 0 ] || { err "Aborting: missing required configuration."; exit 1; }
}

# Short git revision, or "manual" when run outside a checkout.
git_rev() { git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo manual; }
