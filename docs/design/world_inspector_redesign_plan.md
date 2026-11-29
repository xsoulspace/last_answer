# World inspector — complete redesign plan

Status: proposed, 2026-11-29. Product mode: **Operate** (a tool for understanding
and acting on a world), with a game-like spatial representation.

This plan replaces the current inspector, not polishes it. The **primary**
reference is `world_inspector_workbench_reference.html` in this folder — a
subject-first workbench with eight interchangeable views. The earlier
`world_inspector_redesign_reference.html` remains as the detailed contract for
the **World** spatial view inside that workbench. Both are fed by the same
**real** `ecsai --observe` snapshot.

Both references are self-contained (~900 KB): the real snapshot, Three.js core
and module, and prototype code are inlined, so they open from disk with no
server and no network. Controls are not mockups — each changes actual state.

## 1. Sources and decisions already made

The visual direction comes from Codex thread `01a13198-1fbd-7230-b4c5-a21099f43a6f`
("Envision a 4D world inspector", 2026-10-12 → 13) and its prototypes in
`~/.codex/visualizations/2026/10/12/01a13198…/` (`last-answer-world.html`,
`last-answer-observatory.html`, `last-answer-graph.html`, `spatial-world.html`).
Related ZCode/Zed threads: `a1e4de2c… Map harness inspector 4D capability`,
`b3e99d36… MoE: world-scope architecture`, `db303b3b… MoE lens: agent workflow
at scale`, `d1856fce… MoE: workflow chain QA`.

Accepted principles from that thread:

1. **One world, not one world per project.** Project scopes are regions inside
   it. Actors, memory, tools, history, beats and assets belong to the world.
2. **An actor has a graph of participation, not a trail.** Authored, received,
   replied, selected into a projection, dispatched/returned, supported,
   summarized, changed/verified, shared/acknowledged are distinct typed edges.
3. **Time is independent of XYZ.** A historical cut reconstructs recorded
   state; spatial positions stay stable. A spatial slice selects a region; a
   context cut records what an actor could see. They are not the same thing.
4. **Scale through indexed neighbourhoods.** 500+ actors × 5,000+ beats is
   millions of associations. Load bounded neighbourhoods on demand, never the
   whole graph into a scene. Stable ids survive every aggregation.
5. **Continuous LOD with honest distance.** World → neighbourhood → actor →
   episode → beat unfolds in place. Spatial, causal and temporal distance are
   separate and never implied by screen proximity alone.
6. **Game-first presentation.** Icons and geometry before text; compact menus;
   direct manipulation; exact-id access and a chooser for dense overlap.
7. **Moddability from the ground.** Four replaceable layers: skin, projection,
   workbench, capability. World and user state are never owned by a mod.

## 2. Current state (what is wrong)

- `InspectorApp` overlays Answer Rail, lens chips and docks on `Positioned.fill`
  projections, so content sits under chrome — the overlap in the live screenshot.
- Graph lenses read a flattened `InspectorTrace`; `WorldObservation` reads the
  cross-system facts but has no spatial identity, typed edges or index.
- Position, zoom and selection are per-widget state; they do not survive a
  projection switch, so the world feels like separate panels.
- Real clocks are honest now (ADR 0159/0160), but there is no true historical
  cut, no 2D planar slice, no million-beat neighbourhood loading.
- The three Codex prototypes proved the direction and exposed the failure
  modes: covered click targets, clicks lost during playback, fake "history"
  lines between consecutive events. Our fix must never reintroduce them.

### 2.1 Reference revision (2026-11-29, second pass)

The first HTML reference was a static SVG whose rail, timeline, depth and slice
controls changed labels but not the scene. It has been replaced by a real WebGL
scene. What the reference now proves, in the browser, with the real snapshot:

- **Real 3D**: orbit by drag, pan by shift-drag, dolly by wheel; a survey grid of
  19 regions, 96 actors and 253 observed records at deterministic positions.
- **Working projections**: World, Actors, Context cut, Workflow, Memory, Tools
  and Regions each change which objects and edge types are visible.
- **Working time**: the scrubber and playback filter records by their real
  timestamps and update the visible count. Ticks and clock share one UTC basis.
- **Working space controls**: depth slider changes the real Y spread; slice
  flattens to a planar grid view; LOD changes world → neighbourhood → beat.
- **Working inspection**: screen-space picking with a chooser for dense overlap;
  object list, Details and Raw tabs; exact-id jumps from detail fields; search
  that highlights matches; panel open/close; keyboard shortcuts.
- **Honest edges**: only actor authorship and `addressedTo` relations, drawn
  from real ids and split into two edge types; no invented replies or clocks.
- **Responsive**: verified at 1440, 539 and 375 px with no overlapping chrome.
  The design detector reports zero findings.
- **Finish pass**: an independent review found and fixed playback toggling on
  "jump to newest", dead array-valued id jumps, an invisible default grid, two
  contrast failures, desynced search inputs, a misleading count label and
  incomplete tab semantics. Recaptured and rechecked after the fixes.

What it deliberately does **not** yet implement: indexed million-beat
neighbourhoods, editable context-cut tracks, the development mod, or mod
authoring. Those stay phases 2–4.

### 2.2 Subject-first workbench (2026-11-29, third pass)

The spatial reference proved the scene but not the job. A map answers "where is
it?"; it does not answer "what is it, why does it matter, what do I do next?".
The primary reference is therefore now a **subject-first workbench**. The agent's
chosen interaction model: one persistent subject, eight interpretations, and a
target of two interactions from wanting an object to acting on it.

- **Subject persistence**: selecting any object sets the subject; switching view,
  splitting panes, scrubbing time or applying a named view never loses it.
- **Eight views**: Needs attention (computed from real fields), Graph (typed
  neighbourhood), Timeline (clickable real-time marks), Text log (inline object
  chips), Board (real states), Table (sortable real fields), World (the spatial
  scene with a subject beacon), Context cut (perception, not location).
- **Five facets**: Actors / Conversation / Work / Memory / System replace the 19
  harness sections in chrome; the raw section stays visible in Details.
- **Command palette (⌘K)**: resolves exact id, label, `facet:` and `kind:`
  filters; ↵ opens, ⌥G/⌥T/⌥W open into graph/text/world.
- **Addressable identifiers**: ids in Details and the Text log are chips; rows,
  cards, marks and graph nodes are keyboard-reachable objects. Hover or focus
  states why an object is present, with its relation, time and privacy.
- **Lens (F)**: one action opens graph + text + timeline + inspector on the same
  subject. Named views persist locally in the prototype and are labelled as such.
- **Honest actions**: Edit and Dispatch are visibly disabled with `world_act not
  armed`; no fabricated writes. Time, clocks, ids and relations come only from
  the snapshot.
- Verified at 1440 / 1024 / 375 px, inspector starts hidden on narrow screens,
  zero console errors, and `impeccable detect` reports zero findings.

## 3. Target architecture

### 3.1 One derived world scene (authority stays in the harness)

`WorldObservation` (host package, ADR 0160) remains the only cross-system read
contract. Add `SceneGraphModel`: immutable nodes and typed edges derived from
observation records with stable ids, plus a spatial layout key. Layout is
deterministic from record ids and scope keys — never random, never per-frame.

Typed edges only where a real id exists: reply, tool result, summary,
provenance, addressed beat, need actor, shared evidence. Missing id = no edge.

### 3.2 Mods as typed compositions

A mod declares providers; a provider owns implementation:

| Mod | Replaces | Responsibility |
|---|---|---|
| `space_strategy` | current constellation/profiler | 3D orbit/pan/dolly, depth, planar slice, LOD, actor trails |
| `timeline` | current HISTORY band | virtualized tracks, branching, cross-actor links, context-cut editing |
| `context_cut` | current context lens | perception: selected/excluded candidates, private/shared, projection → decision → tool |
| `development` | new | addressable code/contract/test/evidence objects with lenses |

State that survives switching: selection, camera position, historical cut,
pinned evidence, pending change, filter. It belongs to the workspace/session,
not to a mod.

### 3.3 Layout contract (no overlap)

```
header: brand + counts + source freshness
rail: icon-only mode switch (world, actors, cut, workflow, memory, tools, layers)
canvas: one projection, full bounds, one interactive layer
panel: optional bounded right column (events / details)
timeline: bottom transport + scrubber (always reachable)
footer: honest source + status line
```

At <920px the panel narrows; at <640px rail hides and panel becomes fullscreen.
No translucent glass surface may sit above a tappable row.

## 4. Phases

### Phase 0 — freeze the reference (done)
- HTML reference with a real `ecsai --observe` snapshot; real WebGL scene,
  working orbit/pan/dolly, depth, slice, LOD, projections, chooser, panel,
  raw details, search and playback. Rebuilt after the first version's controls
  proved cosmetic.
- Record this plan. No Flutter changes yet.

**Acceptance:** the reference opens from disk with no server, shows real counts
(96 actors / 253 records / 19 regions in the captured snapshot), every visible
control responds, and the design detector reports zero findings.

### Phase 1 — remove the old inspector shell
- Delete `world_inspector_pane.dart`, `app.dart` projection overlays and the
  old graph-lens scaffold from the embedding surface. Keep `TraceSource` and
  `WorldObservation` readers.
- Build the new `WorldShell` in the harness inspector package with the layout
  contract above; product embeds it through one widget.
- Keep `world_observe`/`world_inspector_state` reading the same state.

**Acceptance:** no overlapping chrome; all controls have handlers; screen-reader
tree exposes each region; widget tests at 1440/1024/600/375.

### Phase 2 — spatial mod and stable identity
- `SceneGraphModel` + deterministic layout from `WorldObservation`.
- 3D navigation with orbit/pan/dolly, depth slider, planar slice and flatten.
- LOD tiers with parent boundaries retained on unfold; selection never lost.
- Chooser for overlapping targets and exact-id navigation.

**Acceptance:** selecting any actor/event survives zoom, flatten, and mod switch;
dense clicks resolved through chooser; no fake links.

### Phase 3 — timeline mod and context-cut editor
- Virtualized tracks per actor/thread; real event clocks (ordinal labelled
  `tick+N` when the source lacks clocks).
- Video-editor-like cut tracks: selected sources, excluded candidates,
  private/shared marks, projection → decision → tool action.
- Historical cut reconstructs recorded state without moving spatial positions.

**Acceptance:** scrubbing changes shown events and evidence together; a cut is
displayed as perception, never as spatial proximity; cross-episode links clickable.

### Phase 4 — development mod and mod authoring
- Addressable "pieces of meaning" with lenses: structure, behaviour, evidence,
  runtime, history, experience (from `DEVELOPMENT_WORKBENCH.md`).
- Mods themselves become inspectable artifacts with preview → verify → adopt →
  rollback. Skins, projections, workbenches and capabilities are separate
  declaration types; world/user state is never mod-owned.
- macOS and web use the same typed Dart compositions; Oka holds build/reload
  receipts. Third-party sandboxing and AOT patching stay out of scope.

**Acceptance:** switching skin/projection preserves selection, cut and pending
change; a proposed mod effect is marked "not verified" until a check runs.

### Phase 5 — migration and verification
- Remove legacy surface ids only after parity tests; keep one reader per fact.
- ADR: new "world shell and mods" decision in the harness; amend Last Answer
  design guidance for the graphical workbench while retaining document surfaces.
- Full test suite, live app and web verification, screenshot gates at all widths.

## 5. Governance and risks

- Config authority stays harness-owned; tools remain deny-by-default.
- No second retrieval algorithm; `queryObservation` is the only query path.
- No fabricated clocks, edges, memory or outputs. Honest absence everywhere.
- Private actor memory is visible in debug by owner decision; the privacy tag
  travels with each record so a caller can filter.
- Frozen acceptance oracle unchanged; mod changes never self-accept.
- Risk: real million-beat performance is unproven. Phase 2 must measure with a
  synthetic 512 × 5,120 fixture before claiming scale.

## 6. HTML → Flutter mapping

| HTML reference | Flutter target |
|---|---|
| `#snapshot` JSON | `WorldObservation` + `SceneGraphModel` |
| subject + view + cut state | workspace/session state, survives projection switches |
| command palette (⌘K) | global resolve command, exact-id route |
| universal chips + explain-on-hover | widget keys as agent/UI contract, attribution affordance |
| eight views (inbox/graph/timeline/text/board/table/world/context) | view registry over one read model |
| Lens split layout | multi-pane workspace with bound subject |
| named views | saved view configs (local in prototype) |
| Three.js scene, orbit/pan/dolly | Flutter 3D scene layer (camera + input provider) |
| object / Details / Relations / Raw inspector | `ObservationFacetView` + provenance drawer |
| timeline scrubber + playback | timeline mod transport |
| disabled Edit / Dispatch | deny-by-default `world_act` presentation |

The HTML is a visual and interaction contract, not shipped product code.
