# Voice Agent Notes

This pipeline is tuned for **voice** agents. The specifics that differ from a
text/chat agent:

## App configuration (`agent/app.json`)

- **Streaming model.** Voice requires a bidirectional streaming model — use a
  `*-live` model (e.g. `gemini-3.1-flash-live`). Non-live models do not support
  real-time audio.
- **Audio processing.** Include `audioProcessingConfig.synthesizeSpeechConfigs`
  (per language) to control speech synthesis (e.g. `speakingRate`).
- **Audio evaluations.** To run *audio* goldens, the App needs
  `loggingSettings.evaluationAudioRecordingConfig.gcsBucket`. Without it the
  platform returns `400 BadRequest` for audio evals. Omit it for chat-only.
- **Telephony variables.** `account_id` / `customer_id` are typically injected
  by the telephony platform; declare them in `variableDeclarations`.

## The voice deployment

A **Deployment** is the channel that connects callers to a specific AppVersion.
`promote_deployment.py` creates/updates it with:

| Field | Value (default) | Notes |
|-------|-----------------|-------|
| `channel_type` | `GOOGLE_TELEPHONY_PLATFORM` | Google's telephony integration. |
| `modality` | `VOICE_ONLY` | Voice-only call handling. |
| `app_version` | the freshly created version | what callers will hear. |

Other channel types supported by `cxas-scrapi` (set `CHANNEL_TYPE` in
`config/*.env`):

- `CONTACT_CENTER_AS_A_SERVICE` — Google Cloud CCaaS.
- `TWILIO`, `FIVE9`, `AUDIOCODES` (`CONTACT_CENTER_INTEGRATION`) — partner SIP/telephony.
- `API` — programmatic / bring-your-own audio frontend.
- `WEB_UI` — web widget (chat + voice), supports `modality`, `theme`, `web_widget_title`.

> Phone-number / SIP trunk provisioning is done in the telephony platform (or
> CCaaS) and bound to the deployment out of band; it is intentionally **not**
> templated here so the same `agent/` artifact stays environment-neutral.

## Testing voice behavior in CI

`cxas ci-test` imports an ephemeral copy of the agent and runs:

1. **Tool tests** (`agent/tests/tool_tests.yaml`) — fast, deterministic unit
   tests of each Python tool.
2. **Evaluations** — any goldens/scenarios under `agent/evaluations/` are run
   automatically (skipped if none exist). Add audio goldens for true voice
   coverage once `evaluationAudioRecordingConfig` is set.
