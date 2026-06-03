#!/usr/bin/env bash
# One-time helper to provision Workload Identity Federation (WIF) so GitHub
# Actions can authenticate to a GCP project WITHOUT long-lived service account
# keys. Run once per environment/project. Requires the gcloud CLI and Owner (or
# equivalent) on the target project.
#
# Usage:
#   ./scripts/setup_wif.sh <project_id> <github_owner/repo> [pool_name]
#
# Prints the workload_identity_provider and service_account values to store as
# secrets in the matching GitHub Environment.
set -euo pipefail

PROJECT_ID="${1:?usage: setup_wif.sh <project_id> <owner/repo> [pool]}"
REPO="${2:?usage: setup_wif.sh <project_id> <owner/repo> [pool]}"
POOL="${3:-github-actions-pool}"
PROVIDER="github-provider"
SA_NAME="ces-deployer"
OWNER="${REPO%%/*}"

SA_EMAIL="${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
PROJECT_NUMBER="$(gcloud projects describe "$PROJECT_ID" --format='value(projectNumber)')"

echo ">> Enabling required APIs..."
gcloud services enable iamcredentials.googleapis.com geminicloudassist.googleapis.com \
  --project "$PROJECT_ID" >/dev/null || true

echo ">> Ensuring Workload Identity Pool '$POOL'..."
gcloud iam workload-identity-pools describe "$POOL" --location=global \
  --project "$PROJECT_ID" >/dev/null 2>&1 || \
gcloud iam workload-identity-pools create "$POOL" --location=global \
  --display-name="GitHub Actions Pool" --project "$PROJECT_ID"

echo ">> Ensuring OIDC provider '$PROVIDER' (scoped to owner '$OWNER')..."
gcloud iam workload-identity-pools providers describe "$PROVIDER" \
  --location=global --workload-identity-pool="$POOL" \
  --project "$PROJECT_ID" >/dev/null 2>&1 || \
gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" \
  --location=global --workload-identity-pool="$POOL" \
  --issuer-uri="https://token.actions.githubusercontent.com" \
  --attribute-mapping="google.subject=assertion.sub,attribute.repository=assertion.repository,attribute.repository_owner=assertion.repository_owner" \
  --attribute-condition="attribute.repository_owner == '${OWNER}'" \
  --project "$PROJECT_ID"

echo ">> Ensuring service account '$SA_EMAIL'..."
gcloud iam service-accounts describe "$SA_EMAIL" --project "$PROJECT_ID" >/dev/null 2>&1 || \
gcloud iam service-accounts create "$SA_NAME" \
  --display-name="CES CI/CD Deployer" --project "$PROJECT_ID"

echo ">> Granting the deployer the CES editor role..."
# Adjust the role to the least privilege your org allows. roles/editor is broad;
# prefer a custom role granting only ces.* permissions in production.
gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:${SA_EMAIL}" \
  --role="roles/editor" >/dev/null

echo ">> Allowing the GitHub repo to impersonate the service account..."
MEMBER="principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL}/attribute.repository/${REPO}"
gcloud iam service-accounts add-iam-policy-binding "$SA_EMAIL" \
  --role="roles/iam.workloadIdentityUser" \
  --member="$MEMBER" --project "$PROJECT_ID" >/dev/null

PROVIDER_RESOURCE="projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL}/providers/${PROVIDER}"

cat <<EOF

================================================================================
WIF setup complete for project '${PROJECT_ID}'.

Add these as secrets in the matching GitHub Environment:

  GCP_WORKLOAD_IDENTITY_PROVIDER = ${PROVIDER_RESOURCE}
  GCP_SERVICE_ACCOUNT            = ${SA_EMAIL}
================================================================================
EOF
