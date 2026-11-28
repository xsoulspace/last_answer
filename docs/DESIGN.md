# DESIGN — the Last Answer workspace

> **v2 amendment (2026-11-08):** the two-layer law — *calm chrome,
> living creatures* — and the shadcn-discipline neutral palette. The
> chrome layer keeps every rule below; the creature layer amends exactly
> three clauses (motion, identity, pills), each marked **v2** in place.
> The owner approved the base mockup on 2026-11-08 and directed four
> additions, now law here and in the mockup: the compact actor HUD,
> threads over the conversation graph-tree, point/select/comment over
> live web + native previews, and the tab law — the strip is the
> universal content surface, the rail an activity bar. The interactive mockup remains the
> gate artifact. **Implementation status (2026-11-08 late, plan-v5 waves
> landed):** the v2 tokens (zinc palette, `onAccent`, bundled Inter),
> the tab law's shell anatomy (group-scoped strips, pane-group splits,
> instance tabs, the anchored + picker with runway rows, the Discord
> action bar, the title-bar-is-gone lights zone) and the compact actor
> HUD are IMPLEMENTED; the room UX wave landed on top (unread "N new"
> dividers, replyTo quotes, addressedTo chips, the beat-facts popover,
> watchable actor↔actor `room:` tabs), the CREATURE layer is now live
> (Species/Mood/Blink on the LaWorld actor entities, `CreatureMark`
> painter — one gated blink loop awake, static poses asleep/distressed,
> celebration hop on settle; the two-layer law's living half); the code
> format, the workbench trinity (room dock | artifact | file tree +
> preview lane), attributed change cards, Select→Do and the FREE/PRO
> tier gates shipped the same day. Threads-as-graph-tree and
> point/select/comment remain design law awaiting their product phases
> (the mockup's threads/pick surfaces are the gate, not the code). The
> mockup has known deviations from the shipped skeleton by design: the
> shipped picker is rooms-first, its rows lazy below the fold, and the
> split/fold controls live on the strip's right edge.
>
> **v3 amendment (2026-11-10, owner-directed "first entry as fast as
> possible"):** the rail is cut to THREE buttons — search (the ⌘K
> palette), **actors** (docks the ROOMS COLUMN), settings — and the
> shell ships as TWO PROJECTIONS of ONE layout document
> (`shell.views.v4` plus the `shell.rooms.docked` bool): **chat-first**
> (docked column — DMs/channels/rooms with per-room unread badges and
> create/rename/close management, conversations as group 0's tabs,
> views split right; the grok/Discord/ChatGPT entry) and **workspace**
> (column hidden — free pane groups with native drag-to-split; the
> VSCode entry). A fresh world seeds `#general` ONCE and lands in it
> with the composer focused; the landing inbox remains the no-thread
> face. The tab law is unbroken: the column is navigation chrome (the
> VSCode sidebar grammar), never a tab, never a surface. IMPLEMENTED
> the same day; the drag-to-split half lands with this amendment.
>
> **v4 amendment (2026-11-10 evening, owner's live-dogfood fix list):**
> six laws refined after the first real-machine run. **(1) Lights
> gutter law v2:** the macOS traffic lights ride the LEFTMOST chrome —
> the rail — docked or not; the rooms column's head and every strip
> head are gutter-free (v3's column-head gutter retired: the rail is
> always leftmost). **(2) Channel icon law:** `#` is the channel-kind
> glyph, not an identity — a channel carries a user-settable icon
> (curated glyph or one emoji) on its registry row; rows and tab
> leadings render it, null falls back to `#`. **(3) Attach-menu law:**
> the composer's left button is attach/mention (ONE filtered list over
> actors, channels, rooms, docs + honest-absent plugins/MCP rows); the
> ADR 0129 scope-arm lives INSIDE it as the "Work order…" row, never
> removed. A meta row above the field carries permissions / members /
> channel info for channel rooms. **(4) One-level thread law:** a
> thread spawned off a beat links `parentThreadId` to the ROOT thread
> (Discord/Slack grammar; the harness codec slot's first lived
> consumer); rooms list threads with a `↳ parent` hint. **(5) Actor
> info surface:** `actor:<id>` is a tab family — clicking an actor's
> name (beat row, People, members popover) opens its editable info in
> a split (profile editor + grants + channel memberships). **(6)
> Message hover cluster:** hover fill + reply / edit-own / new thread /
> menu; edit and delete render honest-DISABLED with tooltips naming the
> harness-owned missing verbs (journal is append-only; asks filed in
> the harness surface_gaps ledger). Live-iteration lane: debug-only
> `shell_*` fmtk tools over a mounted-shell bridge; evidence law =
> flutter-native fmtk screenshots only (OS-AX driving retired after it
> crashed the app, 2026-11-10).
>
> **v5 amendment (2026-11-14, owner's models-management ask):** the
> Models surface is THREE LENSES over ONE palette document — Catalog
> (the nested provider → model table), Bindings (the editable cast
> ladder), Observe (daemon controls + health + per-model dispatch
> ledger) — in the hierarchy the owner named (providers first, then
> models), as ONE spreadsheet-style tree that reads on phone, tablet
> and desktop. Five laws. **(1) Nested-table law:** a row per parent,
> children indented one level, verbs on the row that owns them; no
> modal editor, no parallel card list — the table IS the editor, with
> a raw-JSON lane as the advanced view (the Zed rule: named parser
> refusals, never a silent half-parse). **(2) Pane-width law:** rows
> compress by their OWN width (a narrow split pane on a wide window
> reads like a phone), window width (<640 px) only sets the default;
> compressed rows keep identity + count + chevron and move the chip
> run into the expanded block. **(3) Single-gate law:** no tier gate
> on the surface — reading, drafting and Propose are free for every
> seat; the ONE authority gate is the harness's owner-only
> `palette_apply`, whose refusal + recovery render verbatim in the
> dirty bar. **(4) Candidate law:** every lens edits ONE in-memory
> deep copy of the live wire document through a widget-free state
> machine; nothing touches the config file until Apply lands, a
> receipt validates one previous byte-set (stale receipts drop on any
> mutation), and a clean candidate re-bases onto external truth while
> a dirty one keeps its edits. **(5) Bounded-loose law:** content-
> sized chrome (pills, chips, verb buttons) sizes through PADDING,
> never through Center/Align — those expand to the incoming max width
> under bounded-loose constraints (a Wrap or a Row) and stretch every
> pill to the pane; live-caught via the widget inspector, 2026-11-15.
>
> **v6 amendment (2026-11-16, owner-directed "squircle + amend"):**
> two law changes and one enforcement layer, landing with the
> `packages/la_ui_kit` kit rewrite (docs/design/ui-kit-rewrite-2026-11-16.md).
> **(1) Squircle law:** every rounded fill, control and floating
> surface in the kit draws CONTINUOUS-curvature superellipse corners
> (the Discord/iOS grammar) through the kit's `SquircleShape`;
> circular-arc `BorderRadius` retires for kit-drawn surfaces. Radii
> values are unchanged (6–8 px controls, 10–12 px floating). **(2)
> Chrome event-motion amendment:** v2's "chrome never animates for
> its own sake" is amended to: chrome MAY carry event-driven motion
> that answers a user or world action — 120–150 ms press/hover
> settles, overlay scale-and-fade entry, toast slides, a confirm hop.
> Ambient loops, pulsing and attention-seeking idle animation remain
> BANNED in chrome; reduced-motion disables chrome motion too (the
> creature layer keeps its own event budgets, unchanged). The gamified
> dial stays two-layered: chrome motion is feedback, creatures are
> life. **(3) Component-carrier law:** `packages/la_ui_kit` is the ONE
> component carrier of this design law. Product surfaces compose kit
> primitives (LaButton, LaField, LaMenu, LaSelect, LaDialog, LaToast,
> LaTooltip, LaRow, LaSwitch/LaCheckbox, LaSpinner, LaPill, LaScaffold)
> and never Material component widgets (the button family,
> TextField+InputDecoration, AlertDialog/showDialog, popup menus and
> DropdownButtons, SnackBar, Tooltip, ListTile, Scaffold/AppBar,
> Switch/Checkbox/Radio/Slider). Material remains ONLY as the engine
> host (MaterialApp, Theme plumbing) behind a CI-enforced allowlist;
> the kit itself is widgets-layer-only (flutter/widgets + painting +
> flutter_portal), squircle-painted, and reads its colors from the
> `LaUiTheme` extension fed by the existing zinc palette.

> **v7 amendment (2026-11-28, owner-directed de-duplication):** one fact, one
> place. The actor surface renders the name ONCE (the editable heading field),
> the machine facts in ONE mono line (`kind · brainRef`) with verbatim field
> names behind a **Details** disclosure, and the live status in ONE line. The
> descriptor "journal facts" is internal; the user-facing word is Details.
> The Models surface renders brains as ONE spreadsheet-style table (columns
> # / Model / Provider / Brain / State, provider group headers, ↑↓ reorder on
> the row), with health reason, cache, actor bindings and the fallback sentence
> folded into the row's expansion. Providers still own their config document;
> the candidate, Propose/Apply gate, receipts and `.bak` are unchanged. Best
> practice cross-check: opencode (provider→models config, `modelID` alias,
> provider→model→variant layering, local servers as peer providers), Zed
> (explicit model-access paths with auto-discovery), Unsloth (one picker for
> find→download→load→switch→delete→status). Local runtime facts stay on the
> local catalog row; the brain table never duplicates them.

> **v8 amendment (2026-11-28, provider contract + live data):** a provider is
> DATA, not a code path. `transport` is the protocol enum (now including
> `local`, `openai_responses`, `anthropic`, `google`); the local/remote class is
> derived, never a second config key. Both inline config forms have a raw JSON
> door, so a new vendor's headers, aliases, variants and quirks need no new
> field. `detectTransport(baseUrl)` infers protocol and local-server discovery
> offline, with the manual picker always overriding it. A `local` provider owns
> no URL or secret and sits with the Local models block. Live state arrives by
> STREAM/SUBSCRIPTION (the journal growth stream, world beats, MCP
> notifications), never by a short timer; a named, long safety fallback is the
> only acceptable polling, and OS-level facts refresh on demand instead.

This document defines durable visual and interaction rules for Last Answer product UI. The main desktop shell is the reference; each surface inherits its tokens and can add only the controls its job needs. Product truth belongs in [PRODUCT.md](../PRODUCT.md); this file is the visual system, not a claim that every planned capability is implemented.

## Room vocabulary (v4 glossary, owner question 2026-11-10)

One journal, four names by shape — the rooms column's sections ARE this
glossary, and the section tooltips carry it in-product:

- **Thread / room** — the durable append-only conversation in the realm
  journal (ADR 0138): any participants, endless, watchable. "Room" is
  the human word; "thread" is the journal's.
- **Channel** — a room with a REGISTRY ROW: named, persistent,
  human-managed (create / rename / icon / archive). Channels never
  die — closing archives the row, the journal keeps every beat.
- **DM** — a two-participant thread (you + one actor), deduped:
  opening a DM with an actor who shares a two-member channel resolves
  to THAT thread (a two-participant thread IS its DM).
- **Rooms section** — every other thread: actor↔actor rooms, work
  threads, task threads. You watch; you join by addressing.
- **Work thread** — a child thread spawned by a work order (ADR 0129),
  project-SEALED (only granted actors see it), rendered as a card in
  its parent room and as a Rooms row; conversational children (no
  seal) ride the same card with the kind word "thread". ONE level: a
  thread off a thread links to the ROOT.
- **Actor memory** — NOT a room: the actor's private experience log +
  persona + brain binding + grants (the `actor:<id>` info surface).
  Rooms are shared conversation; memory is per-actor standing. A room
  never contains an actor's memory and memory never contains a room.

## Direction

Last Answer is a calm, precise workroom for people and the actors they invite into their work. **Conversation is the primary interaction mode** (v2): rooms with actors are the front door — every other pane (documents, inspector, browser, terminal, settings) is a companion to the rooms, not a competing destination. Work starts from a sentence to an actor; tasks are tools that emerge from conversation, never the door. The shell is present but quiet; the work in each pane carries the attention.

The visual references contribute two useful ideas. The conversation reference has a legible participant list and familiar writing surface. The inspector references make a large shared world explorable through spatial layout, selection, and time. Keep the everyday shell readable and ordinary; let spatial visualization appear where it carries meaning, inside the inspector pane.

The mode is **Operate**. The user is here to work, switch context, inspect, and make decisions. Optimize for orientation, direct manipulation, keyboard access, recovery, and long sessions. This is an application surface, not a promotional dashboard.

**The two-layer law (v2).** The chrome — every navigation, list, form, tab, edge and dialog — is *calm*: shadcn-grade neutral discipline, hairlines, flat surfaces, one shadow, zero decoration. The life lives in ONE layer: the *creatures* — the actors' procedural marks are small living beings whose state is the world's own truth (narration, presence, settlements). Chrome never animates for its own sake; creatures never carry chrome's job. The dial is "expressive cozy": warm, discoverable charm at the identity layer; an undistracting professional instrument everywhere else.

## One workspace, many panes

- Workspaces are the primary scope. The current workspace is always identifiable and can be changed without losing open work.
- Actors and channels are destinations and participants. Search and navigation find identities, threads, files, and panes from the same workspace.
- The center is a serializable pane tree. A pane may show a conversation, document, browser session, world inspector, terminal, or settings. Tabs and splits organize these surfaces; no surface owns a permanent privileged center.
- A surface has one identity and behavior across a context-panel tab, a workspace pane, and an in-app miniwindow. These presentations do not create separate data or controls.
- Settings open as a workspace surface. Context panels are optional companions to the selected pane, not required steps in a separate mode.
- Selection, layout, and zoom are view state. They must not silently mutate shared project meaning.

## Main shell composition

At desktop width, use a narrow global rail, a workspace navigator, a flexible pane canvas, and an optional context panel. Keep the hierarchy stable while letting the user resize or collapse supporting columns.

1. **Global rail (v3)** — THREE stable buttons: universal search, actors (the rooms-column toggle, carrying the total unread badge), settings. The v2 kind-icon bar retired with its cycling law: every destination now lives in ⌘K, the + picker, or an open tab. Icons use one consistent stroke library and have accessible names. The rail does not reorder itself.
2. **Rooms column (v3; the workspace navigator's successor)** — the docked navigation column the actors button toggles: DMs / Channels / Rooms sections over the live realm projections, per-room unread badges, channel create/rename/close, one empty-state CTA. It is CHROME, not a surface: it never becomes a tab, and hiding it changes nothing about open work. The macOS traffic-light gutter rides the RAIL (v4 law), never the column head. The old navigator's roots/files job lives in the filesystem view's tab; workspaces stay manageable from the picker and Settings.
3. **Pane canvas** — a quiet tab strip and the active surface. Tab groups can split in either axis. Each tab shows a short title, an optional state marker, and a close affordance. New-pane discovery is searchable and lists concrete destinations.
4. **Context panel** — details for the selected pane or object: members and presence for a channel, page information for a browser, selected-object details for the inspector. It can be hidden without hiding essential state.
5. **Status edge** — a compact, source-honest line for sync, connection, permission, or task state when relevant. Do not place aggregate world counts here by default.

The default conversation pane is text-native. Authors and timestamps align consistently; messages are not left/right bubbles. The composer stays in a stable location, supports a quiet expanded state, and keeps send and attachment actions visible without a heavy container. Permissions, failures, and task outcomes appear in the conversation's flow with clear attribution and an explicit next action.

## World inspector as a shell surface

The inspector uses the same workspace chrome and pane rules as every other destination. It has a large canvas for the one-world view, a selection-driven detail region, and an optional timeline when time is part of the question. Canvas actions and keyboard/accessibility alternatives operate on the same supported state.

Use semantic zoom: at overview, show project scopes and meaningful relationships; on approach, reveal actors and events; on selection, show their details and available actions. Keep labels readable, preserve user placement when possible, and distinguish authoritative relationships from personal arrangement. Filters must respect visibility before layout or decoration. The timeline controls the view's historical cut; it must not imply live authority when showing a synthetic or historical fixture.

The graph, timeline, filters, event list, and selected-object details are inspector content. Do not promote inspector counters or a glowing network visualization into permanent shell chrome. Label synthetic or historical data visibly.

## Visual system

### Palette

Use a restrained neutral palette suited to long desktop sessions. **v2: zinc-family neutrals** (the shadcn discipline — warmless grays that make content the only color) with the **glade green accent kept** as the product's one signature hue. Dark is the initial reference theme because it supports a spacious inspector canvas, but light is a first-class theme with equal hierarchy and contrast. Derive all widget colors from the semantic theme tokens below; do not create a competing palette per surface.

| Token | Dark reference (v2) | Light reference (v2) | Use |
|---|---|---|---|
| `canvas` | `#09090B` | `#FAFAFA` | App and canvas background |
| `surface` | `#18181B` | `#FFFFFF` | Pane and navigator surfaces |
| `surfaceRaised` | `#27272A` | `#F4F4F5` | Selected rows and quiet raised regions |
| `surfaceOverlay` | `#323236` | `#E9E9EC` | Menus, popovers, floating windows |
| `ink` | `#F4F4F5` | `#18181B` | Primary text and icons |
| `inkMuted` | `#A1A1AA` | `#52525B` | Secondary labels and descriptions |
| `inkQuiet` | `#71717A` | `#71717A` | Timestamps and tertiary metadata |
| `rule` | `#27272A` | `#E4E4E7` | Region boundaries and separators |
| `accent` | `#8DDCC2` | `#176D58` | Keyboard focus, active marker, primary action — the glade, kept |
| `ring` (v2) | `#8DDCC2` | `#176D58` | The focus ring: a 2px offset outline on keyboard travel, never on hover |
| `danger` | `#F87171` | `#DC2626` | Destructive or failed state |
| `caution` | `#FBBF24` | `#B45309` | Pending or attention-needed state |
| `success` | `#8DDCC2` | `#176D58` | Confirmed success |

Treat these as starting theme values, not hard-coded widget colors. Validate normal text to at least 4.5:1, large text to 3:1, and focus/selected indicators to at least 3:1 against adjacent surfaces. If a theme cannot meet that, adjust the theme token rather than making individual labels brighter by hand.

Actor identity is stable and derived from the actor record. Use the deterministic identicon and kind label; avoid random saturated avatar colors. Presence is explicit text where it matters and a small, accessible state mark in dense lists. Never rely on color alone. **v2: the identicon is a creature** — see "The creature layer".

### Typography

Use a highly legible interface sans for navigation and prose, with tabular numerals for time, counts, and budgets. **v2: the interface sans is Inter (SIL OFL), bundled** — the shadcn look is Inter-geometry, and a bundled face makes every platform render the same law; the platform system stack is the fallback. Use a restrained monospace only for code, paths, and measured values. Do not use typewriter styling as generic “technical” decoration.

| Role | Size / line height | Weight | Use |
|---|---:|---:|---|
| Micro | 11 / 16 | 450–500 | Timestamps, quiet state labels |
| Compact | 12 / 17 | 400–500 | Navigator metadata, controls |
| Body | 14 / 20 | 400 | Conversation and document text |
| Emphasis | 15 / 21 | 550–600 | Pane title, selected actor |
| Section | 18 / 24 | 600 | Surface heading |
| Display | 24 / 30 | 600 | Empty-state or settings title only |

Sentence case is the default. Establish hierarchy through size, weight, and spacing, not letter-spaced small caps. Keep long reading measure comfortable; let content surfaces use their own width within the pane.

### Spacing and geometry

- Base spacing unit: 4 px. Common steps: 4, 8, 12, 16, 24, 32.
- Navigator rows: 34–38 px, with a 28–32 px minimum interactive target only where density requires it; touch layouts use at least 44 px targets.
- Region separators: one-pixel hairline. Use whitespace within a region and lines only between meaningful regions.
- Controls and selected rows: 6–8 px corner radius. Floating windows and anchored menus: 10–12 px. **v6: corners are continuous-curvature superellipses (squircles), drawn by the `la_ui_kit` kit — not circular-arc radii.** Avoid pill shapes except for compact status tokens whose shape conveys a real state (v2: the rail's unread badge and the chat's jump-to-latest control are exactly such tokens — the exception, not a new freedom).
- Pane edges align to one grid. Do not add nested cards to represent hierarchy; use indentation, typography, spacing, and selection.

### Elevation and motion

The pane canvas is flat. Menus, popovers, and miniwindows use one quiet raised surface with a thin edge and a soft shadow offset down by 4–6 px. Do not stack multiple shadows or use glass blur as decoration.

Hover and selection settle in 100–150 ms. Split, tab, and panel transitions are brief and reversible. Motion explains where a pane went or what selection changed; **the chrome layer has no ambient loops, pulsing, or attention-seeking animation** (v2 wording: the ban binds chrome; the creature layer's motion law follows). **v6 amendment: chrome MAY carry event-driven motion that answers an action** — press/hover settles (120–150 ms), overlay scale-and-fade entry, toast slides, a confirm hop; ambient loops and idle attention-seeking remain banned, and reduced-motion disables chrome motion too. Respect reduced-motion settings.

**Creature-layer motion (v2).** Creatures animate ONLY on events, never idly: a blink when their beat lands, a squish-and-return on identity tap (≤250 ms), mood transitions with the narration state (150–250 ms), and ONE settlement celebration — a hop plus a small confetti burst (≤400 ms, once per settled PASS). No creature motion while the human is typing or reading mid-scroll; no loops; no sound. Under reduced-motion, creatures are static — state renders through posture alone (the motion-free truth of the same facts). Chrome motion budgets are unchanged by this layer.

### Iconography and identity

Use a single 1.75–2 px outline icon family with a consistent 16/18/20 px size set. Icons accompany ambiguous actions; remove icons that merely repeat visible labels. Use a clear selected treatment, not a filled icon button for every control. Actor marks come from stable identity data; names remain the primary identification.

**The creature layer (v2).** The actor's procedural mark is a small living being, not a logo: the six existing shape families (triad, diamond, leaf, bars, ring, peaks) become SPECIES — deterministic from the actor id, exactly as today's identicon — now with eyes that carry the world's own truth: awake/asleep with the daemon, thinking/generating with the narration state, a settled-PASS celebration, a squish when tapped. The laws:

- **A creature's state is world truth, never decorative fiction.** It sleeps only when the daemon is down; it thinks only when the loop says so. No invented moods, no mascots that talk unasked.
- **Species carries the variety that color must not**: hues stay deterministic and muted (the no-rainbow law stands); shape, eyes and posture do the individuating.
- **The 22 px rail avatar is the creature's everyday home.** Larger creature moments belong to empty and first-run states only (the landing inbox greeter, the first-run "meet your actor", the sleeping-world status edge) — never over content, never between the human and a decision.
- **Creatures ride LaWorld**: their state components live in the in-process ecsly World (fed by the journal fold), animated by fixed-step systems, painted through selector-scoped CustomPainter windows — no setState animation controllers, no per-frame whole-tree rebuilds.
- The kind label (M/A/H) and presence dot remain: a creature never becomes the ONLY carrier of actor type or presence (color-alone and shape-alone bans).

**The compact actor HUD (v2, owner law 2026-11-08).** A room header carries IDENTITY and MOOD, nothing else: creature (20 px, eyes carrying the state), the actor's name, one 6 px pulse while the loop cycles, and a single card button. The facts a debugger needs (brain cast, health, seat, grants, memory) live one tap away in the actor card popover, mono 10.5 px, never in the header line. The law: **the header is game-light — if a fact is not identity or live state, it does not sit between the human and the conversation.** Status words ("thinking", "idle") are titles and creature eyes, not header text; Codex/Cursor/ZCode restraint is the bar, the creature is the difference.

**Threads: the conversation is a graph-tree (v2, Discord law).** Every beat can branch; a branch is its own room with a parent link, not a copy. In the trunk, a branch shows as a thread chip under its parent beat — branch glyph, the faces of who replied, reply count, last activity — and never as nested indentation (depth is unreadable past one level). The chip opens a side pane: parent quote on an accent bar, the branch's beats, its own composer. Unread law rides the same receipts: a thread's unread is a member's fact, badged on the chip and the rail row alike. Actor↔actor rooms and threads share one mechanic: addressing joins, watching does not.

**Point, select, comment: the product is a comment surface (v2, Cursor law).** Any running artifact — web preview in the tokenized loopback, native screen on device — can enter pick mode: point selects one element (accent outline + mono selector tag), select-area draws a dashed marquee over a region. A comment pin on a selection is NOT an annotation tool: sending it mints an addressed beat in the docked room carrying a ref chip (pin · selector · surface), so the actor's reply, work card and attributed diff return to the same thread, and "keep" applies the staged change where the pin points. One picker over web AND native; the ref chip is the contract that keeps a comment addressable after the surface re-renders.

**Tabs are the universal content surface (v2, owner law).** The strip carries the browser/VS Code law: everything openable — a room, a thread, an artifact, a design surface (the web/native picker), an actor page, and every future format (image editing/generation, video, audio, multitrack timelines) — opens as a TAB: persisted by ViewLayout, closable with ×, re-openable from the action bar or the new-tab picker. **Tabs are instances, not singletons**: the same kind opens N times (two design surfaces side by side, each with its own pins, dock and ref chips), because surfaces, editors and rooms all carry per-instance state. **Splits are core, not later**: the split control moves the active tab into a second pane, each pane owning its own tab group — two tabs' content at once, the VS Code anatomy; the comment loop's sanctioned home is a conversation in one pane and its design surface in the other. **The title bar is gone and tab ownership is per editor group (VS Code/Zed anatomy).** Each pane column renders its OWN tab strip with per-group controls (back/forward, split, new-tab) at its head; unsplit, the single group's strip is the window's only top row; the traffic lights ride the RAIL's gutter (v4 law — the rail is always the leftmost chrome), split or not. Chrome budget per pane: one tab strip + at most one toolbar row — view-internal headers are content, not chrome (this is the law that kills the "duplicated top bar" failure mode). A diff is ONE group showing two panes side by side, never two groups. Rounded compact tabs (27 px, radius 8) are the only chrome up top. **The rail is THREE buttons (v3)**: search, actors, settings — the Discord-style kind bar retired with its cycling law. **The actors button docks the rooms column**, and with it the shell's two projections over ONE layout document: docked = chat-first (conversation ids route to group 0, view ids split into the group(s) right, closing group 0's last tab lands on the world face instead of removing the group); undocked = workspace (byte-identical v4 behavior). **Tabs are draggable (v3)**: within a strip to reorder, onto another strip to move, onto a pane's edge to split into a new group at that position — the dashed drop zone and the ghost chip of the approved mockup, never color-only; ⌘\ stays the keyboard split. Room discovery lives in the column, the + picker and the palette; a fresh world seeds `#general` ONCE (the first-entry law) and the composer takes the caret on room entry without ever stealing an edit in progress. The new-tab picker enumerates the format registry: rows openable today plus named runway rows as honest absences. Onboarding/first-run is a BOOT state, never a tab. Usability consequence: a working set is a SET OF TABS ACROSS PANES — restorable, shareable as a layout — and a new content kind is a new tab-view registration on the format registry, never a new shell.

## Responsive behavior

- **Wide desktop (≥1440 px):** navigator, pane canvas, and optional context panel can coexist. Preserve a generous minimum width for the active pane.
- **Compact desktop (1024–1439 px):** navigator can collapse to the global rail; context details become a temporary side panel. Keep the active pane and tab strip visible.
- **Narrow web/tablet (600–1023 px):** show one primary pane; navigator and context panel slide in as explicitly opened drawers. Preserve keyboard and back-navigation behavior.
- **Phone (<600 px):** one pane at a time. Keep workspace, back, pane-switch, and search actions reachable; do not compress the desktop columns. Splits become a pane switcher. Context details open as a pushed sheet or route with a clear return path.

Responsive changes alter presentation, not workspace contents, permissions, or view identity. Reopening a workspace should restore its pane tree as supported by the platform.

## Interaction and state

- Keyboard is first-class on desktop: search, switch pane, close pane, split, and move focus between navigator, canvas, and context panel.
- Direct manipulation and keyboard/accessibility actions call the same product handlers.
- Selection is visible at a glance. Focus is distinct from selection and remains visible on both themes.
- Empty, loading, offline, denied, stale, and error states explain what happened and the available next action. Do not substitute a spinner for durable status.
- Queued or pending work remains inspectable after navigation. Returning to a surface reconstructs its useful state.
- Search covers actors, channels, workspaces, and openable surfaces. Results name their type and location so similar items are distinguishable.
- Destructive actions are undoable when the owning data contract permits it; otherwise describe the consequence before the action.

## Accessibility

Support keyboard navigation, screen-reader names and roles, platform text scaling, reduced motion, visible focus, and high contrast. Do not convey actor type, presence, selection, permission, or verdict by color alone. Keep canvas nodes selectable by keyboard and offer a readable list or detail alternative. Touch targets are at least 44 × 44 px on touch platforms.

## Extension contract for future panes

A new surface (including terminal, world inspector, browser, or document editor) must specify:

- its stable surface identity and user-facing title;
- its natural initial pane size and whether it can appear in a side panel or miniwindow;
- what selection/context it contributes to the shared context panel;
- its keyboard actions and accessible alternative for direct manipulation;
- loading, empty, permission, failure, offline, and recovery states;
- which state is shared project meaning and which state is personal arrangement.

It inherits the shell's type, spacing, focus, selection, surface, and motion tokens. It may add semantic colors only when they represent a durable domain state and meet contrast requirements.

## Avoid

- A fixed chat center with all other surfaces treated as secondary tools. (v2 note: conversation is the primary INTERACTION mode — the door — but the pane law stands: artifacts, inspector and terminal are peers of the rooms, never hidden tools of a chat app.)
- A second navigation system inside inspector, browser, or settings that duplicates workspace navigation.
- Rainbow actor colors, decorative node clouds, status dashboards, or metrics without a source and task purpose.
- Rounded boxes around every control, message bubbles, or cards used only to partition the layout.
- Small caps as a replacement for hierarchy, tiny low-contrast timestamps, and color-only state.
- Creature motion that carries no world fact (v2): an idly dancing mascot, a mood with no source, a celebration for nothing settled.
- Fake live data. Concept material uses clearly identified synthetic examples.
