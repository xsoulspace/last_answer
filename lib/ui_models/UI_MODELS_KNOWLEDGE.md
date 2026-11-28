# UI_MODELS_KNOWLEDGE.md

**Owns:** the Models surface (DESIGN v5, v7 spreadsheet) — ONE palette
document rendered as a provider-first tree plus a brain spreadsheet
(`models_view.dart` header/daemon strip/dirty bar, `catalog_lens.dart` local
catalog + `models.brains.table` + provider classes + subscriptions + ACP)
+ the agent-config document (`agent_config/` — Zed-style agent_config.json,
persistence io/prefs, settings pane, subscription account panes).

**One row per brain (v7):** the table's columns are `# / Model / Provider /
Brain / State / Used-by`; provider changes are group headers, ↑↓ reorders the
cast entry on its row, and health reason / cache / actor chips / fallback
sentence fold into ONE expansion (`models.brainDetail.<id>`). Local checkpoints
keep Download/Load/Unload and the status word on their own catalog row — never
a second copy on the brain row. Do not reintroduce a parallel ladder list.
The legacy `→ ladderNext` chips are RETIRED: `ladderNext` is declared
escalation *intent* from harness config, not a live fallback, so an arrow beside
a transient `failed` health lies. `policySentenceFor` and `EscalationNarration`
are the only narration of order and of what actually happened.

**Edit-model JSON door:** the inline form has a `models.form.json.toggle` next
to its title; it replaces the settings rows with a raw field
(`models.form.json.field`) seeded with the exact candidate model row. In that
door the `id` lives in the document, so the separate id field is hidden. Confirm
rides `PaletteCandidateModel.replaceModelFromJson`, which keeps nested
`capabilities` and unknown keys verbatim and names a `jsonInvalid` refusal.
The whole-document lane (`models.json.toggle`) is a separate, unchanged verb.

**Configurable providers (ADR 0158, harness + app):** `transport` is the
protocol field — a closed enum now including `local`, `openai_responses`,
`anthropic` and `google`. Provider class is DERIVED (`local` → on-device), never
a config key. Optional provider keys `display_name`, `headers`, `extra_body`,
`discovery`; optional model keys `model_id` (wire alias), `display_name`,
`variants`, `quirks`. A new OpenAI-compatible gate (or Anthropic/Responses/
Gemini/local lane) is a DATA edit: use the provider or model JSON door, or the
form's offline `detectTransport(baseUrl)` inference (manual picker overrides).
`local` providers drop `base_url` and `credential_env`; their binding belongs to
the harness composition root, and they sit in the Local models block. No
per-vendor code changes.

**How to extend:** model surface verbs ride the widget-free
`PaletteCandidateModel`; config keys go through the `agent_config/` doc, never
shared_preferences directly. LANE-TRUTH + ZED REASONING + BOUNDED-LOOSE +
ONE-FACT-ONE-PLACE laws: see the maintain-last-answer skill and
`docs/DESIGN.md` v7.
