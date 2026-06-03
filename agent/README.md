# `agent/` — Voice Agent Source of Truth

This directory is the **declarative source of truth** for the CX Agent Studio
(CES) voice agent. The CI/CD pipeline imports exactly this directory into each
environment with `cxas push`.

The files here are a working **starter** so the pipeline lints and tests
end-to-end out of the box. Replace them with your real agent by exporting it
from your authoring project:

```bash
./scripts/export_agent.sh dev      # wraps `cxas pull` into ./agent
```

## Layout

| Path | Purpose |
|------|---------|
| `app.json` | App-level config: root agent, model, audio/voice, variables, eval thresholds. |
| `agents/<name>/<name>.json` | An agent definition. `name` MUST equal the directory name. |
| `agents/<name>/instruction.txt` | The agent's natural-language instruction (referenced from the JSON). |
| `tools/<name>/<name>.json` | A custom tool definition. `displayName` MUST equal `name`. |
| `tools/<name>/python_function/python_code.py` | The tool implementation. `context` is a runtime global. |
| `tests/tool_tests.yaml` | Tool unit tests executed by `cxas ci-test`. |
| `evaluations/`, `evaluationDatasets/`, `evaluationExpectations/` | (Optional) golden / scenario evals; auto-run by `cxas ci-test` when present. |

> **Voice specifics:** the model must be a streaming `*-live` model and
> `audioProcessingConfig` should be present. The channel binding (Google
> Telephony Platform, `VOICE_ONLY`) is created by the deploy pipeline, not by
> these files — see [`docs/VOICE_AGENT.md`](../docs/VOICE_AGENT.md).
