# ADR 0041 — In-app bots can read, remember and retrieve

- Status: accepted
- Date: 2026-11-28
- Extends: ADR 0023/0024 (bot host), ADR 0121 (declared actions), ADR 0122
  (context viewport), ADR 0136 (cache projection), harness ADR 0095/0096
  (memory sections)

## Context

In-app model actors (`local:`, `openrouter:`, `subscription:`, palette
`cast:`) had a persona, a brain and a journal window — but no tools. The
native client could render tool contracts and parse calls, yet no
`ToolRegistry` was passed to `infer` and `ToolDef.execute` was never
invoked. A declared action envelope therefore failed with
`tool_call_unbound` and surfaced as `degraded:`/`failed:`. The same bots
had no durable memory at all; only daemon-backed actors and external
coding seats got the harness `agent_memory` surface.

Long texts made both gaps visible. The model saw a quantized tail window
but could not pan back to an omitted beat; a 30k-char beat could decide
the tier by average estimate; and disclosure was gated on `compressed`,
so a 42-beat thread at W=24 dropped 18 beats while telling the model
nothing.

## Decision

### 1. One projection, two paths

`ContextPlan.resolve` now accepts actual per-beat character lengths and
the absolute beat number. It computes the quantized front itself and
reports `omittedBeats`/`pageStart`, so disclosure is driven by the
window actually built, never by a separate flag. A new shared module in
`xsoulspace_agentic_host` (`dispatch_projection.dart`) is the one home for
head+tail span projection, viewport disclosure and speaker-turn grouping.
Both the in-app bot host and the daemon actor loop call it, so the same
page projects identically on either backend.

### 2. The missing host half of tooling

`ActorBrain` gains `generateWithTools`, which threads a `ToolRegistry`
through the engine isolate into `client.infer`. Execution stays on the
host; the isolate only renders contracts and parses calls. A
`BotDispatchLoop` ports the proven `RealmActorToolLoop` shape: sorted
contracts in the frozen head, append-only turns across rounds, declared
JSON envelopes for brains without a native tool channel, idle/work
bounds, a repeat-stall breaker, named repair/invalid-action results and
head+tail result projection with a pan route.

Streaming is preserved: round one still streams token-by-token to
narration; if it emitted a tool envelope, the loop executes that already
generated text instead of paying for a second first round. Tool activity
is narrated and never becomes a partial durable beat; the final answer
is still one `session.say`.

### 3. Deny-by-default posture

The read floor (`thread_read`, bounded by `afterBeat`/`limit`) is always
available. `thread_search`, `say`, durable tool-activity beats and memory
are armed only by an explicit `realm_bot_tools` key in the harness-owned
config document, read through the existing propose/apply door. No bot
gets credentials, `local_seat`, shell/run, operator verbs or the debug
app-MCP intents (those are external-driver surfaces, not model tools).

### 4. Memory and retrieval

`HarnessMemoryTools` is reused with an app workspace resolver and a
host-injected actor id: a bot writes its own private log, never the
human's or another actor's. A bounded 480-byte `wake` rides the volatile
tail before the addressed beat; a best-effort `note` records one concrete
actor-scope fact after the reply. Transcript content is never copied to
the commons. `thread_search` returns keyword hits with a `droppedHits`
count and names `page-only` when the harness world ray index is offline,
instead of pretending a full ray ran.

## Consequences

- Cache law survives: contracts are sorted, the head is byte-stable, all
  volatile state (disclosure, tool results, memory wake, ray hits) rides
  the tail, and each tool round strictly appends turns.
- A local bot can now answer about beat 3 of a long thread via
  `thread_read` instead of guessing from a compressed tail.
- Privacy: actor memory is per actor with host-injected identity; project
  scope stays sealed; commons is never auto-populated from conversations.
- Product gate from `0003-agents-live-in-docs.md` is honoured: memory is
  off until the owner arms it through the harness config.

### 5. Observability closed (2026-11-28 follow-up)

- `realm_bot_tools.toolBeats` now writes one durable, typed
  `bot-tool-activity` attachment per tool call. The conversation renders
  it as a compact monospace row (key `worldchat.tool.<thread>#<beat>`);
  tool-activity beats are excluded from the bot-chain and echo guards, so
  observability never changes turn-taking. Narration remains the live
  preview and the final answer remains one durable beat.
- `thread_search` now calls the ONE harness `raycastBeatsDetailed`
  algorithm over a `BeatRelations` adapter materialized from the already
  authority-filtered page (`lib/data_journal/realm_ray.dart`). There is no
  second retrieval algorithm. Keyword hits enter first; focused-thread
  beats follow; `keywordHitsDropped` is reported. A named `page-only`
  fallback remains only for an algorithm refusal.
- The shell's `inspector` tab is the FULL `WorldInspectorPane` again —
  status rule and ranked needs, 3D scene, 2D bands, command palette and
  persisted binding — now fed by `AppWorldTraceSource`: Last Answer's
  tasks, work items, telemetry, permissions, verdicts, narrations, beats
  and tool activity materialize into the harness `InspectorTrace` model.
  The earlier reduction to a short read was a misdiagnosis: the pane's
  SOURCE (a paired-session registry) was empty, not the instrument. The
  short duplicate surface was removed, the fullscreen page got a real
  `/home/inspector` route, and `world_inspector_state` reports both the
  pane projection and live service facts.
- Small-cast hygiene: the durable answer for a local cast comes from the
  SAMPLED non-streaming path (the native stream ignores temperature and
  repetition penalty and decoded argmax loops on the signature line);
  think-span/EOS cleanup runs on the accumulated stream, not per delta;
  a historical runaway beat is collapsed on READ before it re-enters as
  assistant turns; the `say` tool and `cleanBotReply` share the same
  sanitizer; ChatML role words and stray closing tags never land in a
  beat. A debug-only dispatch packet (prompt shape, sampling path,
  cleanup stages, echo decision) rides the inspector trace, never a
  durable beat.

### 6. World graph inspector and data honesty (2026-11-28 follow-up)

- The embedded `inspector` tab now mounts the harness `GraphLensView` by
  default (four points of view over ONE derived graph: constellation,
  profiler, causal, context). The fullscreen `/home/inspector` route keeps
  the 3D scene. There is still only ONE graph renderer — it lives in the
  harness inspector package (ADR 0159); this app only wires it.
- Gate A removed the last dishonest clock: `AppWorldTraceSource` never
  stamps `DateTime.now()` on a world record. A real event clock is used
  verbatim; one missing clock switches the WHOLE trace to a deterministic
  ordinal `tick+N` axis declared through `InspectorTrace.clockMode`. Rows
  that share a sample tick are never presented as simultaneous events.
- Causal keys come from world records only (`replyTo`, `threadId`, task and
  session ids). A null id produces no edge. Needs carry the real actor
  resolved from the named task/permission, or stay unattributed — never a
  verdict id masquerading as an actor. The `fail:`/`perm:` prefixes were
  removed from the loud line; raw field names live behind **Details**.
- Telemetry is structured (`telemetryByActor` with rounds, calls and token
  counts) and prints units ("cache 40 of 100 tokens (40%)"). The last
  dispatch packet hydrates one honest context frame: character counts stay
  characters, and missing candidate/token data is named in `absences`.
- The command palette can no longer promise actions it cannot run: needs
  and commands read the same world-derived records instead of an empty
  paired-session registry.

## Falsifiers

1. A bot asked about beat 3 of a 200-beat thread calls `thread_read` and
   answers correctly without replaying the whole thread.
2. Consecutive dispatches keep the prefix property: round *k*'s prompt is
   a prefix of round *k+1*'s, with no cache-hit regression.
3. A 30k-char beat no longer evicts the rest of the window.
4. A narrowed window prints the exact omitted count even when
   `compressed == false`.
5. A tool envelope never yields `tool_call_unbound`.
6. One durable final beat per dispatch; tool activity is never a partial
   answer.
7. A private note written by one bot is unreadable by another actor.

## Acceptance evidence

- `fvm flutter analyze`: no errors.
- `test/coding_agent/dispatch_wiring_test.dart`: 10/10.
- Harness `test/dispatch_projection_test.dart`: 5/5.
- Targeted suites: `bot_context_plan_test`, `realm_bot_host_narration_test`,
  `cast_brain_defer_test`: all passing.
