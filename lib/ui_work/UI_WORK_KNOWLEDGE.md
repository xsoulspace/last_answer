# UI_WORK_KNOWLEDGE.md

**Owns:** the ONE Work screen — `work_view.dart` (the derived board and
the one composer), `work_item_surface.dart` (an item's own tab, the one
detail; also the read-only record of an adopted pre-item queue row) and
`work_format.dart` (shared words and inks, `WorkDraft`/`WorkAdmission`/
`WorkRun`, `workItemSurfaceId`, `workColumnOf`). LA ADR 0040 is the law.

**Law:** the screen keeps nothing. Rows come from `WorldStateService.workItems`,
which is the harness's own `task list` read as the device human (fallback: the
journal's `work_items` rows). Every button is a verb of the in-process `task`
tool; a refusal is the harness's envelope, rendered verbatim.

**The board:** columns are DERIVED (`workColumnOf`): Done when closed, In
progress when an attempt holds a lease, Blocked when the status says so, else
Open. Done shows only on "All". Presets: `work.filter.needsMe`, `.open`, `.all`,
`.kind.*`. Below 760 px the columns stack. Keys: `work.view`, `work.board`,
`work.column.<open|progress|blocked|done>`, `work.row.<itemId>`,
`work.item.<id>.kind|headline|status|reason`.

**The composer:** `work.new` → `work.new.dialog` (`kind.*`, `title`, `body`,
`definitionOfDone`, `trackOnly`, `create`). Idea/goal → `itemCreate`
in-process. Task → the shell's `WorkRun` seat lane (it runs), unless "track
only" or no lane is mounted (`work.new.trackHint`).

**The detail:** `work:<itemId>`; a pre-item record (`show['kind'] == null`)
renders its receipt (`work.item.legacyRecord`) and a Cancel.

**Shell seam:** `surfaces.dart` builds `WorkView` for `work` AND for the
retired `boards` id, and mounts `_runThroughSeat`. The inbox's running rows
open the same tab (`LandingInbox.onOpenWork`).

**Decided elsewhere, not built here (LA ADR 0040 decisions 11–13):** a
paired device reaches the same world through the mesh — harness ADR 0072
laws 3–5 on LA ADR 0013 / 0039 — so the mesh request board is NOT retired
by the Work screen; it only has no section on it yet. The human reads every
workspace's items all the time, and a workspace opens as its own tab on
request (LA ADR 0039 decision 1). The one read cannot answer that today:
the harness list (`taskVisibleTo`, ADR 0151) shows a workspace row only to
an actor bound to its project or to its creator. Add the workspace grouping
and the tab only once the list can answer them.

**Test law:** a REAL `RealmControlStore` under `testWidgets` settles only
through an `_until(tester, done)` loop — never `pumpAndSettle`. A leaf does
its first read in `didChangeDependencies`. In the kit, wrap a label-bearing
segment of a `Row(mainAxisSize.min)` in `Flexible`. Never `dart format`
existing LA files; regenerate l10n from the three arbs.
