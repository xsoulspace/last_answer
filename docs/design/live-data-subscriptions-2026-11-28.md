# Live data by subscription, not by timer (2026-11-28)

Owner direction: polling and short timers are a bad pattern here because ecsai
natively supports streams and notifications. This note records the redesign
that removed the periodic stutter (items 4 of the 2026-11-28 review).

## Topology

```
Directory.watch()  ─┐
                    ├─ one shared watchLogGrowth broadcast stream per journal file
45s named safety ───┘        │
                             ├─ LaWorldFeed      (world commits)
                             ├─ RealmChatService (threads + beats)
                             ├─ RealmBotHost     (dispatch pump)
                             └─ WorldStateService (journal/task/telemetry refresh)
```

- `pkgs/xsoulspace_agentic_harness/lib/src/log/log_watch.dart` keeps a
  process-global map keyed by file path. Identical paths share ONE
  `Directory.watch()` and ONE broadcast stream; consumers fan out from it.
- The fallback `Timer.periodic` is **not created** while the directory watch is
  healthy. It is named `kWatchSafetyPollInterval` (45s) and only starts when
  the watch is unavailable or dies (or a test shortens it explicitly).
- `WorldStateService` refreshes once at shell start and then on journal
  notifications. A single named long safety refresh exists only for lanes with
  no notification stream; short polling is gone.

## Local models budget

OS memory has no ecsai stream. `LocalModelsState` therefore **does not poll**:
it senses once when the Models surface opens and again after install / delete /
load / unload, with a budget cursor that notifies only when the memory facts or
a fit verdict actually changes. The compatibility names `startBudgetPolling`
and `stopBudgetPolling` remain as no-op/on-demand shims so callers do not break.

`MemoryFacts.current()` in `dart_flutter_packages` reuses a 5s device-global TTL
and coalesces concurrent senses into one `vm_stat` + two `sysctl` reads. Public
API unchanged.

## Inspector

The 500ms `setState` poll is replaced by event-driven wakes: one sample on
open/expand/bind, a `WorldStateService` notifier subscription, and one named
30s safety timer that skips entirely when the pane is collapsed and unbound.
A value-equal sample (signature of `trace.toJson()`) fires no `setState`.

## Telemetry grouping

`groupTelemetryByCast` memoizes its result against a cheap signature of the
cast bindings plus `(actor, at)` pairs, so unrelated rebuilds no longer
re-sort every cast.

## Honest limits

- The app's `WorldStateService` daemon/executor health lane may still lack an
  MCP notification stream; its safety refresh must be named and long, not a
  hidden 1–5s timer.
- `append_log.dart` / `realm_control_store.dart` in the harness still declare
  500ms defaults; `log_watch.dart` guards those paths with a 100ms early-out
  threshold so production runs remain timer-free.
- LIBS tests could not be run locally: the checkout has a pre-existing
  `test_core 0.6.21` / overridden `test_api 0.7.13` mismatch that breaks the
  runner. `dart analyze` for the touched LIBS file is clean.
