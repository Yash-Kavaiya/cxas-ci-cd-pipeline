# Architecture

## Resource model (CES v1beta)

CX Agent Studio organizes a voice agent into a small set of resources. The
pipeline maps cleanly onto them
([RPC reference](https://docs.cloud.google.com/customer-engagement-ai/conversational-agents/ps/reference/rpc/google.cloud.ces.v1beta),
[REST reference](https://docs.cloud.google.com/customer-engagement-ai/conversational-agents/ps/reference/rest/v1beta-overview)):

| Resource | Role in this pipeline |
|----------|-----------------------|
| **App** | The agent application. One per environment (`config/*.env → APP_ID`). |
| **Agent / Tool / Toolset / Guardrail** | The agent's contents, version-controlled in `agent/`. |
| **AppVersion** | Immutable snapshot created on every deploy (`cxas push --create-version`). The unit of promotion and rollback. |
| **Deployment** | A channel binding (e.g. Google Telephony Platform, `VOICE_ONLY`) that points at one AppVersion and serves live traffic. |

```
agent/ (git)  --push-->  App  --create-version-->  AppVersion(N)
                                                       │
                                  Deployment "voice-live" ──serves──> live callers
                                  (update_deployment.app_version = AppVersion(N))
```

## Environments

One **GCP project per environment** (`acme-ces-dev/qa/uat/prod`) is the
recommended isolation boundary: separate quotas, IAM, logging, and telephony
numbers. Each maps to a **GitHub Environment** of the same name, which supplies:

- scoped secrets — `GCP_WORKLOAD_IDENTITY_PROVIDER`, `GCP_SERVICE_ACCOUNT`;
- protection rules — required reviewers / wait timers that gate promotion.

The **same** `agent/` artifact is deployed to every environment; only the
target App and identity differ. This guarantees what you tested in `qa` is byte
-for-byte what reaches `prod`.

## Promotion flow

```
PR opened ──► pr-validate.yml ──► cxas lint + cxas ci-test (ephemeral app in dev)
   │                                   └─ tool tests + goldens/scenarios if present
   ▼
merge to main ──► deploy.yml
                    dev  (auto)
                     └─► qa   (requires reviewer)
                          └─► uat  (requires reviewer)
                               └─► prod (requires reviewer + wait timer)
```

`deploy.yml` runs the stages as dependent jobs (`needs:`), each calling the
reusable `_deploy.yml`. On `push` only `dev` runs; promotion to `qa/uat/prod`
is triggered manually via *Run workflow* with a target, and each stage stops at
its environment's approval gate.

## Rollback

Every deploy leaves an immutable AppVersion behind. To roll back, re-point the
live deployment at a known-good version:

```bash
# list versions to find the target resource name
cxas versions list --app-name "$APP_ID"

# re-point the live voice deployment (no new push)
python3 scripts/promote_deployment.py \
  --app-name "$APP_ID" \
  --deployment-id voice-live \
  --version-name "projects/.../apps/.../versions/<GOOD_VERSION>"
```

## Security

- **Keyless auth.** GitHub Actions authenticate via Workload Identity
  Federation (OIDC) — no service-account keys are stored. The provider is
  scoped to this repository's owner.
- **Least privilege.** `setup_wif.sh` grants `roles/editor` for convenience;
  in production replace it with a custom role limited to the `ces.*`
  permissions the deployer needs.
- **No secrets in git.** `config/*.env` holds only non-secret identifiers;
  credentials live in GitHub Environment secrets.
