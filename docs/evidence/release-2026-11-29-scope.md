---
status: current
evidence_type: decision
date: 2026-11-29
scope: release-candidate scope freeze for an everyday-usage Last Answer build
claim_tested: what a defensible release candidate may claim today, derived from repo evidence
proof_level: decision record; no build or test claim is made here
commands_or_sources:
  - docs/NORTH_STAR.mdx (value paths + non-goals)
  - PRODUCT.md (capabilities + "maturity varies" statement)
  - docs/evidence/current-status.mdx (named non-claims)
---

# Release scope freeze — 2026-11-29

This record is the Phase 1 decision for a credible everyday-usage release
candidate. It narrows claims; it does not assert that gates are green (that
is measured separately in `release-2026-11-29.mdx`).

## In scope — may be claimed only when its own gate is green

1. Local-first document/workspace: writable documents, typed project state,
   attributed history, diffs/threads/provenance that survive a session.
2. Local persistence + backup/restore: localDb (default, not a replication
   target), filesystem, gitOffline, github; canonical `last-answer-data.json`.
3. Conversations/shell: docked rooms, DM/channel/room, pane tree, interrupt
   survival, accessibility/semantic keys, one-decision-per-screen.
4. Agent-assisted work with visible consent: ACP client launching ACP agents;
   deny-by-default permissions; human can see, veto, stop.
5. Mechanical verdicts with stated spend for delegated work; queued is not
   running; failures are classified data.

## Out of scope — must NOT be claimed in this release candidate

- Two-device / mesh verdict convergence (ledger records it as observed only
  headlessly + with a scripted harness; real-app host auto-run not green).
- Real AFM on-device session (only bundling/launch proven).
- Operator-console R9, external ACP client operating Last Answer.
- "On-device local model does reliable everyday tasks" — measured failures:
  `text_unanswered` / `declared_tool_output_invalid` for Qwen3.5-0.8B,
  repetition and context contamination, ~12 s/beat, 8192-token window.
- Domain projection / weighted codemap inheritance — a future feature, not a
  release gate (see the harness-side discussion; nothing shipped here).
- World-inspector HTML reference / web profile as core product evidence —
  optional projection, separately proven on the harness side.
- Commercial use (license is PolyForm Noncommercial 1.0.0).

## Release gate order (phases 2–8)

1. Gates: `just gen`, `just gen-l10n`, `just fix`, analyze, full test.
2. Test triage: separate real regressions from flaky/order-dependent ones.
3. l10n parity across all three arbs + CI check.
4. Durability: backup/restore + migration no-data-loss + atomic write.
5. Sovereignty: grants visible/revocable, no silent edits/network, honest
   verdicts.
6. Reproducible build for the minimum platform set + sandbox decision.
7. Version + honest CHANGELOG + evidence ledger with non-claims.

## Rule

No self-declared acceptance. Every claim cites a command or a source; a check
that was not run is recorded as **unrun**, never as passed. Nothing pushed.
