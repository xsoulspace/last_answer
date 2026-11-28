# ADR 0040: One Work screen — a view of the harness

- Status: Proposed — implemented 2026-11-27, uncommitted on `dev` at the
  time of writing; the harness half is committed (`ecsai_harness`
  2ea22486). Decisions 11–13 record the owner's review of the same day;
  11 and 12 are not built.
- Date: 2026-11-26 (first draft), 2026-11-27 (rewritten to the merged
  design on the owner's direction: "the board is just a view to harness;
  the same should hold for the work screen — merge them into one";
  reviewed by the owner the same day).
- Decision-maker: pending the owner's review. Built on the harness's
  ADR 0154 (any reader contributes), ADR 0155 (work items on the beat
  plane) and ADR 0156 (the resident daemon owns a demand-driven
  executor).
- Amends: [0039](0039-realm-task-board-wiring.md) — its "one substrate,
  two projections" kept THREE substrates and the law "planning cards
  never become journal rows"; this ADR keeps ONE. Amends the supervised
  world arm (leg B gap G1 of
  [ecsai-modelscope-first-priority-2026-11-05](../design/ecsai-modelscope-first-priority-2026-11-05.md)
  §3 declared TWO components; this ADR declares one).

## Context

Before this ADR a user met five status vocabularies for one question —
"where is this work?": the queue state (`queued`, `leased`, `succeeded`,
`failed`, `cancelled`), the board lanes (`requested`, `running`,
`completed`), the plan grid's free-form columns (`backlog`, `doing`,
`done`), the mesh rows (`requested`, `running`, `completed`, `failed`)
and the item status. The Boards tab stacked three stores; the Work tab
reused two of them as "lenses". Both tabs created dead work by default
(a card did nothing until a second "delegate" op made a separate queue
row from its title; an item created in Work never ran). A planning card
without a mesh backend lived only in the open tab. On the machine this
was built on, the journal held 24 queue rows and no item, so the Work
tab would have opened on an empty list.

What was true in all of it: only the queue strip read the harness.

## Decision

1. **The screen keeps nothing.** It renders what the harness answers.
   The rows are the harness's own `task list`, read in-process as the
   device human — the same call every seat makes. What the human sees
   is what an actor sees: the same rows, the same order (open first,
   addressed to the caller first, newest first), the same visibility
   law, and the pre-item queue rows the list adopts. With no seated
   human (a hermetic shell) or a refused list the item rows are read
   off the journal directly and the adoption is not available.
2. **One unit: the item** (an idea, a goal, a task). An attempt is shown
   inside its item, never as a top-level row. A pre-item queue row
   appears as a read-only adopted record with its status DERIVED from
   the queue state (`queued` → open, `succeeded` → verified, anything
   else → failed: an unproven outcome is a visible failure) and the
   queue receipt as its detail.
3. **One status vocabulary: the item's.** Attempt words appear only
   inside the item.
4. **One screen (`work`): a board derived from status and live
   attempts, never hand-placed.** Open (no live attempt), In progress
   (an attempt holds a lease), Blocked (the status, its reason on the
   card), Done (closed; shown only on "All"). Presets: Needs me
   (addressed to the human, or blocked), Open / All, by kind. A narrow
   window stacks the columns.
5. **One detail: the item's tab** (`work:<itemId>`). The inbox's
   running rows and every adopted record open it; `TaskDetailDialog`
   is retired by absorption.
6. **One composer.** One field and one tap for kind. An idea or a goal
   is created in-process and never runs. A TASK RUNS BY DEFAULT: it is
   admitted through the app's own seat, with its title, body and
   definition of done on the same admission, so an actor takes it under
   the resident daemon. "Track only" is the exception; with no seat
   serving the project a task is tracked and the sheet says so.
7. **The planning grid is retired as a store.** No screen reads or
   writes planning cards; decomposition is the `parent` link between
   items. The mesh planning replica stays attached only so a device
   still on an older build keeps receiving the file it already holds.
8. **The `boards` tab is retired by absorption.** The id keeps
   resolving — to the Work view — so a persisted layout never breaks;
   it is no longer offered in the picker.
9. **Queue health rides the header** (running, queued, waiting on you,
   with the executor's presence) and the status edge.
10. **The executor's presence is journal data** and **the arm declares
    the daemon only** — unchanged from the first draft of this ADR
    (harness ADR 0156): `startSupervisedWorld` converges one component;
    `schedulerLive`/`schedulerPid` are gone.
11. **The mesh stays; the Work screen does not retire it** (owner,
    2026-11-27: "we will need mesh wired to tasks"). A paired device
    reaches the world as standing decisions already say: it finds the
    world through the pairing, reads it through the facade, writes
    tasks through the doc mesh, and earns in-world verbs as a
    pairing-minted seat over a seat transport — harness
    [ADR 0072](https://github.com/xsoulspace/ecsai_harness/blob/main/docs/decisions/0072_paired_device_world_access.md)
    laws 3, 4 and 5 — on the substrate [0013](0013-mesh-task-board-over-ecsly-world-sync.md)
    built and [0039](0039-realm-task-board-wiring.md) stage 4 wired.
    Two units still exist, the mesh request row and the work item. In
    this change the mesh section left the merged screen, so a paired
    device's request has no place on it: an open gap, not a decision.
    [0039](0039-realm-task-board-wiring.md)'s owner decision 2 stands
    meanwhile (a delegated turn is never a queue row).
12. **Every workspace's items, all the time; a workspace opens as its
    own tab on request** (owner, 2026-11-27). This restates
    [0039](0039-realm-task-board-wiring.md)'s owner decision 1 —
    workspace scoping is a filter, never separate boards — and
    [0014](0014-harness-world-interface.md)'s law that a sector is a
    lens: one substrate, and the default lens is everything. NOT BUILT.
    The one read answers under the harness's visibility law (harness
    ADR 0151), which shows a workspace row only to an actor bound to
    its project or to its creator. Where the human's cross-workspace
    read is granted is the open question: harness
    [ADR 0090](https://github.com/xsoulspace/ecsai_harness/blob/main/docs/decisions/0090_shared_world_project_scopes_and_participant_identity.md)
    §3 keeps read visibility a grant, and a participant's kind is
    never permission.
13. **One human, several devices** (owner, 2026-11-27: "for the current
    time, yes, it just me — or other actors which are also on my device
    (for example two macs + android app + web on android)"). The devices
    are one participant with one lease each (harness ADR 0090 §2,
    [ADR 0099](https://github.com/xsoulspace/ecsai_harness/blob/main/docs/decisions/0099_participant_sessions_and_transport_leases.md)),
    so "Needs me", steering and cancel follow the actor, never the
    device; the actors on those devices are their own participants.
    Nothing here changes the identity law, and nothing of it is built
    by this ADR.

## What it costs

- Items live in the host's journal. A paired device holds no copy: it
  reaches them through the standing mesh decisions (decision 11) —
  reading through the facade and, until the seat rung lands, writing
  tasks as mesh requests. No custom column names, no manual ordering.
  On the machine this was built on no persisted planning or mesh board
  file existed under `~/Library`.
- Decision 12 is not built: the screen has no all-workspaces view and
  no per-workspace tab, and the one read cannot yet answer it. It is a
  view away, and one grant away — not a store away.
- Pre-item history is read-only except Cancel.

## Evidence

On the machine it was built on, 2026-11-27 (all `fvm flutter test
--no-pub`):

- `test/coding_agent/work_view_test.dart` 7/7, three consecutive runs:
  the derived columns (a lease is "in progress", a blocked item carries
  its reason, a pre-item record sits in Done and is named), the presets,
  a narrow window, and — against a REAL `RealmControlStore` — the
  composer creating a goal in-process and an item surface posting and
  moving an item.
- `world_state_service_test.dart`: the one read adopts a pre-item queue
  row as a read-only record whose detail is the queue receipt; the
  item verbs; queue health. 29 in the file, 105 with the touched files.
- `test/shell`, `test/coding_agent`, `test/automations` and the two mesh
  board files together: 910 pass / 45 fail WITH this change against
  907 / 50 with it stashed. Five tests pass that failed before (they
  opened the Boards picker entry); one test fails on both sides — the
  same full-AppShell pending-timer red in the same group, re-pinned
  1:1 to the Work view.
- `fvm flutter analyze` on every changed file: no errors, no warnings;
  `dart run tool/check_ui_gates.dart` green; `just gen-l10n`.
- Harness: the list row carries three more facts (`statusReason`,
  `definitionOfDone`, `projectId`) and the ORIENTATION row stays
  compact — `seat_orient_test` SO-2 caught the larger row shrinking
  the cut from eight rows to six and holds at eight. item verbs, seat
  orient, task verbs, task visibility, work items, executor supervisor:
  54 passing.

## Non-claims

- Exercised live once, on 2026-11-27, after the seat and the daemon were
  rebuilt: a goal created through the composer reached the journal, opened
  its tab and appeared on the board. No task was admitted through the seat
  from this screen and no live executor served one.
- The "run by default" admission is proven only against the harness's
  `create` contract in tests; whether a given project's seat binds a
  check is the world's answer, rendered verbatim when it refuses.
- The 45 remaining failures are PRE-EXISTING on this machine (the
  full-AppShell harness's pending timers, the local model catalog, agent
  doc regions, a verification profile). Named here, not fixed.
- `lib/ecs_plugins/boards/` (the planning and mesh replicas, their wire
  goldens) stays. The mesh task board is not legacy storage: it is the
  paired device's write path for tasks (decision 11). No screen reaches
  it except the document surfaces that serve mesh handoffs, and
  Settings.
## Non-claims

- Exercised live once, on 2026-11-27, after the seat and the daemon were
  rebuilt: a goal created through the composer reached the journal, opened
  its tab and appeared on the board. No task was admitted through the seat
  from this screen and no live executor served one.
- The "run by default" admission is proven only against the harness's
  `create` contract in tests; whether a given project's seat binds a
  check is the world's answer, rendered verbatim when it refuses.
- The 45 remaining failures are PRE-EXISTING on this machine (the
  full-AppShell harness's pending timers, the local model catalog, agent
  doc regions, a verification profile). Named here, not fixed.
- `lib/ecs_plugins/boards/` (the planning and mesh replicas, their wire
  goldens) stays. The mesh task board is not legacy storage: it is the
  paired device's write path for tasks (decision 11). No screen reaches
  it except the document surfaces that serve mesh handoffs, and
  Settings.
- Nothing here was exercised live, and on 2026-11-27 no coding seat
  could have: the served seat is the pre-change build and a seat
  drops its tools from a session after four idle hours (harness
  `surface_gaps.md`, same date).
