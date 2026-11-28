/// The Work module (harness ADR 0154 / 0155 / 0156; LA's work-items
/// plan, phase 5): the ONE Work screen — work items, the queue board and
/// the planning cards behind one tab — and an item's own surface for the
/// `work:<itemId>` tabs. Presentation only: the item's law is the
/// harness's, read and written through `WorldStateService`.
library;

export 'work_format.dart';
export 'work_item_surface.dart';
export 'work_view.dart';
