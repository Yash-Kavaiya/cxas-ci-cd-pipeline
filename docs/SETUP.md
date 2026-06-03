# Setup Guide

End-to-end setup for the voice-agent CI/CD pipeline.

## 0. Prerequisites

- A GCP project **per environment** (`dev`, `qa`, `uat`, `prod`) with the
  Customer Engagement Suite / CX Agent Studio API enabled.
- `gcloud` CLI authenticated with rights to create IAM resources in each project.
- This repository on GitHub.
- Python 3.10–3.14 locally.

## 1. Install the tooling locally

```bash
pip install -r requirements.txt
# The pre-GA CES v1beta client ships as a tarball (official docs):
wget https://storage.googleapis.com/gassets-api-ai/ces-client-libraries/v1beta/ces-v1beta-py.tar
pip install ces-v1beta-py.tar
gcloud auth application-default login
gcloud auth application-default set-quota-project acme-ces-dev
cxas --help
```

## 2. Configure Workload Identity Federation (keyless CI auth)

Run once per project. The helper creates a pool, an OIDC provider scoped to
your GitHub org, a `ces-deployer` service account, and the IAM bindings:

```bash
./scripts/setup_wif.sh acme-ces-dev   Yash-Kavaiya/cxas-ci-cd-pipeline
./scripts/setup_wif.sh acme-ces-qa    Yash-Kavaiya/cxas-ci-cd-pipeline
./scripts/setup_wif.sh acme-ces-uat   Yash-Kavaiya/cxas-ci-cd-pipeline
./scripts/setup_wif.sh acme-ces-prod  Yash-Kavaiya/cxas-ci-cd-pipeline
```

Each run prints a `GCP_WORKLOAD_IDENTITY_PROVIDER` and `GCP_SERVICE_ACCOUNT`.

## 3. Create the GitHub Environments

In repo **Settings → Environments**, create `dev`, `qa`, `uat`, `prod`. For each:

- **Secrets:** add the two values printed by `setup_wif.sh` for that project.
- **Protection rules** (`qa`, `uat`, `prod`): add **Required reviewers**; add a
  **wait timer** for `prod`. `dev` needs no gate (auto-deploys on merge).

> These reviewer gates are what make the `dev → qa → uat → prod` promotion
> require human approval — no extra workflow code needed.

## 4. Point config at your resources

Edit `config/<env>.env` for each environment:

| Variable | Meaning |
|----------|---------|
| `PROJECT_ID` | GCP project for this environment. |
| `LOCATION` | CES location (`global` or a region, e.g. `us-central1`). |
| `APP_ID` | Full App resource name `projects/<p>/locations/<l>/apps/<id>`. |
| `VOICE_DEPLOYMENT_ID` | Stable id of the live voice deployment (e.g. `voice-live`). |
| `CHANNEL_TYPE` / `MODALITY` | Voice channel binding (defaults: telephony + voice-only). |

The App referenced by `APP_ID` must exist in each project. Create it once:

```bash
cxas create "Voice Support Agent" --app-id voice_support_agent \
  --project-id acme-ces-dev --location global
```

## 5. Import your real agent

Author the agent in the CX Agent Studio console, then export it into the repo:

```bash
./scripts/export_agent.sh dev      # cxas pull -> ./agent
git checkout -b import-agent
git add agent && git commit -m "Import voice agent from dev" && git push -u origin import-agent
```

Open a PR — `pr-validate.yml` lints and runs the ephemeral CI test.

## 6. Deploy & promote

- **Auto:** merging to `main` deploys to **dev**.
- **Promote:** *Actions → Deploy Voice Agent → Run workflow*, choose the target
  environment. The pipeline runs `dev → … → target`, pausing at each
  environment's approval gate.

## Troubleshooting

| Symptom | Likely cause |
|---------|--------------|
| `Permission denied` / WIF errors in CI | Environment secrets missing or provider not scoped to this repo owner. Re-check step 2–3. |
| `Reference not found` on push | A tool/agent `displayName` does not match its `name`/directory. Run `cxas lint`. |
| `400 BadRequest` on audio evals | `evaluationAudioRecordingConfig.gcsBucket` not set in `app.json` (voice only). |
| `Deployment '...' does not exist` | First deploy creates it automatically; if you see this, confirm `VOICE_DEPLOYMENT_ID` matches `config/*.env`. |
| Could not determine created AppVersion | The `cxas push` output format changed; check the deploy log and update `deploy.sh`'s parse. |
