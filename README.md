# CX Agent Studio — Voice Agent CI/CD Pipeline

GitOps-style CI/CD for a **CX Agent Studio (Customer Engagement Suite / CES)
voice agent**, promoting a single source-of-truth agent through
**`dev → qa → uat → prod`** using [`cxas-scrapi`](https://github.com/GoogleCloudPlatform/cxas-scrapi)
and GitHub Actions with keyless **Workload Identity Federation**.

> Built against the official CES guidance for
> [exporting](https://docs.cloud.google.com/customer-engagement-ai/conversational-agents/ps/export)
> and [deploying](https://docs.cloud.google.com/customer-engagement-ai/conversational-agents/ps/deploy)
> conversational agents, the
> [v1beta REST/RPC API](https://docs.cloud.google.com/customer-engagement-ai/conversational-agents/ps/reference/rest/v1beta-overview),
> and the [`cxas-scrapi` SCRAPI docs](https://googlecloudplatform.github.io/cxas-scrapi/stable/).

---

## How it works

The agent is stored declaratively in [`agent/`](agent/) (the export of
`cxas pull`). On every change the pipeline lints it, tests it against an
ephemeral agent, then promotes the **same artifact** environment by environment.
Each environment is a separate GCP project and a separate
[GitHub Environment](https://docs.github.com/actions/deployment/targeting-different-environments)
whose protection rules provide the manual approval gates.

```mermaid
flowchart LR
    PR[Pull Request] -->|lint + ci-test\nephemeral agent| Gate{green?}
    Gate -->|merge to main| DEV[Deploy DEV]
    DEV -->|manual approve| QA[Deploy QA]
    QA -->|manual approve| UAT[Deploy UAT]
    UAT -->|manual approve + wait| PROD[Deploy PROD]
```

Each **Deploy** stage runs `scripts/deploy.sh`, which:

1. `cxas lint` — structural / best-practice validation.
2. `cxas push --to <APP_ID> --create-version` — imports the agent and cuts an
   immutable **AppVersion**.
3. `promote_deployment.py` — binds the environment's **voice deployment**
   (Google Telephony Platform, `VOICE_ONLY`) to that new version (create on
   first run, update thereafter). This is the "promote to live traffic" step.

Because deploys go through versions + a stable live deployment, **rollback** is
just re-pointing the deployment at a previous version (see
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md)).

---

## Repository layout

```
.
├── agent/                     # Source of truth (cxas pull output) — the voice agent
│   ├── app.json               # App config: root agent, live model, audio, variables
│   ├── agents/root_agent/     # Agent definition + instruction
│   ├── tools/                 # Python function tools
│   └── tests/tool_tests.yaml  # Tool tests run by `cxas ci-test`
├── config/                    # Per-environment, non-secret values (project/app/deployment)
│   ├── dev.env  qa.env  uat.env  prod.env
├── scripts/
│   ├── common.sh              # shared helpers
│   ├── lint.sh                # cxas lint
│   ├── ci_test.sh             # lint + ephemeral ci-test
│   ├── deploy.sh              # push + version + promote (per env)
│   ├── promote_deployment.py  # create/update the voice deployment
│   ├── export_agent.sh        # cxas pull into ./agent
│   └── setup_wif.sh           # one-time Workload Identity Federation setup
├── .github/workflows/
│   ├── pr-validate.yml        # PR: lint + ci-test (ephemeral)
│   ├── pr-cleanup.yml         # PR closed: delete temp agent
│   ├── deploy.yml             # dev→qa→uat→prod promotion pipeline
│   └── _deploy.yml            # reusable per-environment deploy job
├── Dockerfile                 # hermetic image for the CI test lifecycle
├── requirements.txt
└── docs/                      # ARCHITECTURE, SETUP, VOICE_AGENT
```

---

## Quick start

1. **Provision identity** (once per environment/project):
   ```bash
   ./scripts/setup_wif.sh acme-ces-dev  Yash-Kavaiya/cxas-ci-cd-pipeline
   ```
   Store the printed `GCP_WORKLOAD_IDENTITY_PROVIDER` and `GCP_SERVICE_ACCOUNT`
   as secrets in the **`dev`** GitHub Environment. Repeat for `qa`, `uat`, `prod`.

2. **Point config at your projects** — edit `config/*.env` (`PROJECT_ID`,
   `APP_ID`, `LOCATION`, `VOICE_DEPLOYMENT_ID`).

3. **Add approval gates** — in repo *Settings → Environments*, add Required
   Reviewers to `qa`, `uat`, `prod` (and a wait timer on `prod`).

4. **Bring your agent** — author in the console, then:
   ```bash
   ./scripts/export_agent.sh dev   # cxas pull -> ./agent
   git add agent && git commit -m "Import voice agent" && git push
   ```

5. **Ship it** — merge to `main` auto-deploys **dev**. Use *Actions → Deploy
   Voice Agent → Run workflow* and pick a target (`qa`/`uat`/`prod`) to promote.

Full setup details: [`docs/SETUP.md`](docs/SETUP.md).

## Run locally

```bash
pip install -r requirements.txt          # + the CES v1beta tarball (see docs/SETUP.md)
gcloud auth application-default login
./scripts/lint.sh                         # lint the agent
./scripts/ci_test.sh dev "[Local] smoke"  # ephemeral test agent in dev
./scripts/deploy.sh dev                   # deploy + promote to dev
```
