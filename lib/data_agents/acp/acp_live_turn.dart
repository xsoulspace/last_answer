/// One ACP prompt turn, folded in memory while the actor is working.
///
/// The journal stays append-only: this folder is the live view, and the
/// bridge says once when the stream ends. Beat text is spoken prose.
/// Thoughts, tools, plans, and a failed or multi-part message ride an
/// `acp-turn` attachment.
library;

import 'package:headless_core/headless_core.dart';

/// Attachment kind for a settled ACP turn.
const acpTurnKind = 'acp-turn';

/// Attachment schema version.
const acpTurnVersion = 1;

/// Tool preview cap. The stored preview includes a visible ellipsis.
const acpToolPreviewCap = 240;

/// Thought cap, before the visible ellipsis.
const acpThoughtCap = 4000;

const _ellipsis = '…';

/// What an ACP actor is doing right now.
enum AcpNarrationState { idle, listening, thinking, generating, failed }

/// One ACP actor's narration. The host publishes thinking, generating,
/// and failed onto the existing bot narration map.
final class AcpNarration {
  const AcpNarration({required this.state, required this.since, this.detail});

  final AcpNarrationState state;
  final DateTime since;
  final String? detail;
}

/// The live turn a chat pane renders above the work strip.
final class AcpLiveTurn {
  const AcpLiveTurn({
    required this.actorId,
    required this.threadId,
    required this.segments,
  });

  final String actorId;
  final String threadId;
  final List<AcpTurnSegment> segments;
}

/// One block of a turn, in arrival order.
sealed class AcpTurnSegment {
  const AcpTurnSegment();

  Map<String, Object?> toJson();
}

/// Agent reasoning. [text] already includes a visible ellipsis when
/// [truncated] is set.
final class AcpThoughtSegment extends AcpTurnSegment {
  const AcpThoughtSegment({
    required this.text,
    this.messageId,
    this.truncated = false,
  });

  final String text;
  final String? messageId;
  final bool truncated;

  @override
  Map<String, Object?> toJson() => {
    'type': 'thought',
    'text': text,
    'messageId': ?messageId,
    if (truncated) 'truncated': true,
  };
}

/// Spoken prose.
final class AcpMessageSegment extends AcpTurnSegment {
  const AcpMessageSegment({
    required this.text,
    this.messageId,
    this.failed = false,
  });

  final String text;
  final String? messageId;
  final bool failed;

  @override
  Map<String, Object?> toJson() => {
    'type': 'message',
    'text': text,
    'messageId': ?messageId,
    if (failed) 'failed': true,
  };
}

/// One tool call. Later updates with the same [id] change this row.
final class AcpToolSegment extends AcpTurnSegment {
  const AcpToolSegment({
    required this.id,
    required this.title,
    this.status,
    this.kind,
    this.name,
    this.preview,
    this.truncated = false,
  });

  final String id;
  final String title;
  final String? status;
  final String? kind;
  final String? name;
  final String? preview;
  final bool truncated;

  @override
  Map<String, Object?> toJson() => {
    'type': 'tool',
    'id': id,
    'title': title,
    'status': ?status,
    'kind': ?kind,
    'name': ?name,
    'preview': ?preview,
    if (truncated) 'truncated': true,
  };
}

/// One plan row.
final class AcpPlanEntry {
  const AcpPlanEntry({required this.content, required this.status});

  final String content;
  final String status;

  Map<String, Object?> toJson() => {'content': content, 'status': status};
}

/// The agent's plan. A later plan replaces these entries in place.
final class AcpPlanSegment extends AcpTurnSegment {
  const AcpPlanSegment(this.entries);

  final List<AcpPlanEntry> entries;

  @override
  Map<String, Object?> toJson() => {
    'type': 'plan',
    'entries': [for (final entry in entries) entry.toJson()],
  };
}

/// The folded turn: ordered segments plus the prose the journal will say.
final class AcpTurnSnapshot {
  const AcpTurnSnapshot(this.segments);

  final List<AcpTurnSegment> segments;

  /// Spoken message texts, in order, joined by a blank line.
  String get prose {
    final parts = <String>[
      for (final segment in segments)
        if (segment is AcpMessageSegment && segment.text.trim().isNotEmpty)
          segment.text.trim(),
    ];
    return parts.join('\n\n');
  }

  bool get isEmpty => segments.isEmpty;

  /// A thought, a tool, a plan, a failed message, or more than one
  /// message. A single successful message is beat text only.
  bool get needsAttachment {
    final messages = segments.whereType<AcpMessageSegment>().toList();
    if (segments.any((final segment) => segment is! AcpMessageSegment)) {
      return true;
    }
    if (messages.length > 1) return true;
    return messages.any((final message) => message.failed);
  }

  /// Nothing to say: no prose and nothing the attachment would carry.
  bool get saysNothing => prose.trim().isEmpty && !needsAttachment;

  Map<String, Object?> attachment() => {
    'kind': acpTurnKind,
    'version': acpTurnVersion,
    'segments': [for (final segment in segments) segment.toJson()],
  };
}

/// Reads an `acp-turn` attachment. Any other attachment returns null.
AcpTurnSnapshot? acpTurnOf(final Iterable<Object?> attachments) {
  for (final raw in attachments) {
    if (raw is! Map) continue;
    final map = Map<String, Object?>.from(raw);
    if (map['kind'] != acpTurnKind || map['version'] != acpTurnVersion) {
      continue;
    }
    final segments = <AcpTurnSegment>[];
    final rawSegments = map['segments'];
    if (rawSegments is List) {
      for (final item in rawSegments) {
        if (item is! Map) continue;
        final segment = _segmentFromJson(Map<String, Object?>.from(item));
        if (segment != null) segments.add(segment);
      }
    }
    return AcpTurnSnapshot(List<AcpTurnSegment>.unmodifiable(segments));
  }
  return null;
}

/// Folds prompt updates into one ordered turn.
final class AcpTurnFolder {
  final List<_Segment> _segments = <_Segment>[];

  void clear() => _segments.clear();

  /// Sticky title of the latest in-progress tool, when one is open.
  String? get activeToolTitle {
    String? title;
    for (final segment in _segments) {
      if (segment is _Tool && segment.status == 'in_progress') {
        title = segment.displayTitle;
      }
    }
    return title;
  }

  void apply(final AcpTurnSignal signal) {
    switch (signal) {
      case AcpMessageSignal():
        _appendMessage(signal.text, signal.messageId);
      case AcpThoughtSignal():
        _appendThought(signal.text, signal.messageId);
      case AcpToolSignal():
        _tool(signal);
      case AcpPlanSignal():
        _plan(signal);
      case AcpHostTextSignal():
        _hostText(signal);
      case AcpHostObservationSignal():
        _observe(signal);
    }
  }

  /// A signal wins. Legacy text, titled tools, and plan texts still fold
  /// so a scripted update that predates signals keeps its order.
  void applyUpdate(final AcpPromptUpdate update) {
    final signal = update.signal;
    if (signal != null) {
      apply(signal);
      return;
    }
    final delta = update.textDelta;
    if (delta != null && delta.isNotEmpty) {
      apply(AcpMessageSignal(delta));
      return;
    }
    final message = update.message;
    if (message != null && message.isNotEmpty) {
      apply(
        AcpToolSignal(
          toolCallId: message,
          title: message,
          status: update.toolStatus,
        ),
      );
      return;
    }
    final plan = update.planEntries;
    if (plan != null) {
      apply(
        AcpPlanSignal([
          for (final entry in plan)
            AcpPlanSignalEntry(content: entry, status: 'pending'),
        ]),
      );
    }
  }

  AcpTurnSnapshot snapshot() => AcpTurnSnapshot(
    List<AcpTurnSegment>.unmodifiable([
      for (final segment in _segments) segment.toPublic(),
    ]),
  );

  void _appendMessage(
    final String text,
    final String? messageId, {
    final bool provisional = false,
  }) {
    if (text.isEmpty) return;
    if (messageId != null) {
      for (final segment in _segments.reversed) {
        if (segment is _Message && segment.messageId == messageId) {
          segment.raw += text;
          return;
        }
      }
    } else if (_segments.isNotEmpty) {
      final last = _segments.last;
      if (last is _Message &&
          last.messageId == null &&
          !last.provisional &&
          !provisional) {
        last.raw += text;
        return;
      }
    }
    _segments.add(
      _Message(raw: text, messageId: messageId, provisional: provisional),
    );
  }

  void _appendThought(final String text, final String? messageId) {
    if (text.isEmpty) return;
    _Thought? target;
    if (messageId != null) {
      for (final segment in _segments.reversed) {
        if (segment is _Thought && segment.messageId == messageId) {
          target = segment;
          break;
        }
      }
    } else if (_segments.isNotEmpty) {
      final last = _segments.last;
      if (last is _Thought && last.messageId == null) target = last;
    }
    if (target == null) {
      target = _Thought(messageId: messageId);
      _segments.add(target);
    }
    if (target.truncated) return;
    final next = target.raw + text;
    if (next.length <= acpThoughtCap) {
      target.raw = next;
      return;
    }
    target
      ..raw = next.substring(0, acpThoughtCap)
      ..truncated = true;
  }

  void _tool(final AcpToolSignal signal) {
    _Tool? tool;
    for (final segment in _segments) {
      if (segment is _Tool && segment.id == signal.toolCallId) tool = segment;
    }
    if (tool == null) {
      tool = _Tool(signal.toolCallId);
      _segments.add(tool);
    }
    final title = signal.title?.trim() ?? '';
    if (title.isNotEmpty) tool.title = title;
    if (signal.status != null) tool.status = signal.status;
    if (signal.kind != null) tool.kind = signal.kind;
    if (signal.name != null) tool.name = signal.name;
    final lines = signal.contentLines;
    if (lines == null) return;
    if (lines.isEmpty) {
      tool
        ..preview = null
        ..previewTruncated = false;
      return;
    }
    _setPreview(tool, lines.first);
  }

  void _plan(final AcpPlanSignal signal) {
    final entries = [
      for (final entry in signal.entries)
        AcpPlanEntry(content: entry.content, status: entry.status),
    ];
    for (final segment in _segments) {
      if (segment is _Plan) {
        segment.entries = entries;
        return;
      }
    }
    _segments.add(_Plan(entries));
  }

  void _hostText(final AcpHostTextSignal signal) {
    switch (signal.phase) {
      case 'delta':
        if (signal.text.isEmpty) return;
        final open = _provisional();
        if (open != null) {
          open.raw += signal.text;
          return;
        }
        _segments.add(_Message(raw: signal.text, provisional: true));
      case 'settled':
        final open = _provisional();
        if (open != null) {
          open
            ..raw = signal.text
            ..provisional = false
            ..failed = false;
          return;
        }
        if (signal.text.isEmpty) return;
        _segments.add(_Message(raw: signal.text));
      case 'failed':
        final open = _provisional();
        if (open != null) {
          open
            ..failed = true
            ..provisional = false;
          return;
        }
        _segments.add(_Message(raw: signal.text)..failed = true);
      default:
        break;
    }
  }

  void _observe(final AcpHostObservationSignal signal) {
    switch (signal.kind) {
      case 'status':
        final open = _latestInProgress();
        if (open != null) {
          _setPreview(open, signal.detail);
          return;
        }
        _addObservation(signal);
      case 'toolResult':
      case 'terminalSummary':
        final match = _matchTool(signal.label);
        if (match != null) {
          _setPreview(match, signal.detail);
          return;
        }
        _addObservation(signal);
      default:
        _addObservation(signal);
    }
  }

  void _addObservation(final AcpHostObservationSignal signal) {
    final label = signal.label.trim();
    final tool = _Tool('obs:${label.isEmpty ? 'note' : label}')
      ..title = label.isEmpty ? 'note' : label
      ..status = 'completed';
    _setPreview(tool, signal.detail);
    _segments.add(tool);
  }

  _Message? _provisional() {
    for (final segment in _segments.reversed) {
      if (segment is _Message && segment.provisional) return segment;
    }
    return null;
  }

  _Tool? _latestInProgress() {
    _Tool? open;
    for (final segment in _segments) {
      if (segment is _Tool && segment.status == 'in_progress') open = segment;
    }
    return open;
  }

  _Tool? _matchTool(final String label) {
    if (label.isEmpty) return null;
    _Tool? fallback;
    for (final segment in _segments.reversed) {
      if (segment is! _Tool) continue;
      final titled = segment.title == label || segment.name == label;
      if (!titled) continue;
      if (segment.status == 'in_progress') return segment;
      fallback ??= segment;
    }
    return fallback;
  }

  void _setPreview(final _Tool tool, final String detail) {
    if (detail.isEmpty) {
      tool
        ..preview = null
        ..previewTruncated = false;
      return;
    }
    if (detail.length <= acpToolPreviewCap) {
      tool
        ..preview = detail
        ..previewTruncated = false;
      return;
    }
    tool
      ..preview = '${detail.substring(0, acpToolPreviewCap)}$_ellipsis'
      ..previewTruncated = true;
  }
}

AcpTurnSegment? _segmentFromJson(final Map<String, Object?> json) {
  final text = json['text'] as String? ?? '';
  switch (json['type']) {
    case 'thought':
      return AcpThoughtSegment(
        text: text,
        messageId: json['messageId'] as String?,
        truncated: json['truncated'] == true,
      );
    case 'message':
      return AcpMessageSegment(
        text: text,
        messageId: json['messageId'] as String?,
        failed: json['failed'] == true,
      );
    case 'tool':
      return AcpToolSegment(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        status: json['status'] as String?,
        kind: json['kind'] as String?,
        name: json['name'] as String?,
        preview: json['preview'] as String?,
        truncated: json['truncated'] == true,
      );
    case 'plan':
      final raw = json['entries'];
      final entries = <AcpPlanEntry>[
        if (raw is List)
          for (final item in raw)
            if (item is Map)
              AcpPlanEntry(
                content: item['content'] as String? ?? '',
                status: item['status'] as String? ?? '',
              ),
      ];
      return AcpPlanSegment(entries);
    default:
      return null;
  }
}

sealed class _Segment {
  AcpTurnSegment toPublic();
}

final class _Message extends _Segment {
  _Message({required this.raw, this.messageId, this.provisional = false});

  String raw;
  String? messageId;
  bool provisional;
  bool failed = false;

  @override
  AcpMessageSegment toPublic() =>
      AcpMessageSegment(text: raw, messageId: messageId, failed: failed);
}

final class _Thought extends _Segment {
  _Thought({this.messageId});

  String raw = '';
  String? messageId;
  bool truncated = false;

  @override
  AcpThoughtSegment toPublic() => AcpThoughtSegment(
    text: truncated ? '$raw$_ellipsis' : raw,
    messageId: messageId,
    truncated: truncated,
  );
}

final class _Tool extends _Segment {
  _Tool(this.id);

  final String id;
  String title = '';
  String? status;
  String? kind;
  String? name;
  String? preview;
  bool previewTruncated = false;

  String get displayTitle => title.isEmpty ? id : title;

  @override
  AcpToolSegment toPublic() => AcpToolSegment(
    id: id,
    title: displayTitle,
    status: status,
    kind: kind,
    name: name,
    preview: preview,
    truncated: previewTruncated,
  );
}

final class _Plan extends _Segment {
  _Plan(this.entries);

  List<AcpPlanEntry> entries;

  @override
  AcpPlanSegment toPublic() => AcpPlanSegment(List<AcpPlanEntry>.of(entries));
}
