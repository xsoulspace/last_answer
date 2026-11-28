/// Last Answer's fold of EVERYTHING observable from the live app services
/// into the harness's ONE read model ([WorldObservation], ADR 0160).
///
/// The privacy decision (owner ruling, ADR 0041 §7): all three memory
/// sections — actor, project and commons — are folded and attributed; the
/// DEBUG UI may render every one of them. [ObservationRecord.privacy] still
/// travels with each record so a reader can filter honestly: `actor` is a
/// private log, `project` is workspace-sealed, `commons` is realm-public
/// and `volatile` (narration, dispatch packets) is never durable. The READ
/// surface ships in release; write verbs stay deny-by-default and
/// harness-config gated (see `lib/mcp/observation_mcp_tools.dart`).
///
/// DATA HONESTY LAW (the same gate as `AppWorldTraceSource`): an id comes
/// from a source row, a clock comes from a source field parsed with
/// [DateTime.tryParse], a link comes from a recorded relation, and a
/// missing fact becomes a NAMED absence. `DateTime.now()` is used exactly
/// once — the observation's own `asOf`. A record with no clock stays
/// clockless; no sample time is ever stamped on it.
library;

import 'package:headless_core/headless_core.dart' show ActorProfile;
import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/realm_world.dart' show RealmWorld;
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_browser/browser_windows.dart';
import 'package:lastanswer/ui_documents/agent_doc_surface.dart';
import 'package:lastanswer/ui_inspector/observation_assets_stub.dart'
    if (dart.library.io) 'observation_assets_io.dart'
    as local_assets;
import 'package:lastanswer/ui_inspector/world_inspector_pane.dart';
import 'package:lastanswer/ui_shell/app_shell.dart';
import 'package:lastanswer/ui_workbench/workbench_screen.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

/// The source id this fold writes. A harness journal fold uses its own
/// source id; [mergeObservations] keeps both and attributes duplicates.
const String appObservationSource = 'lastanswer-app';

/// Every section this source promises to fill (or name an absence for).
/// The catalog/UI contract: a controller can ask for any of these names.
const List<String> kAppObservationSections = <String>[
  'chat/channels',
  'chat/dms',
  'chat/threads',
  'chat/beats',
  'actors/roster',
  'actors/presence',
  'tasks/work',
  'tasks/detail',
  'memory/actor',
  'memory/project',
  'memory/commons',
  'thinking/narration',
  'assets',
  'permissions/grants',
  'world/health',
  'ui/surfaces',
];

/// A tiny resolver so the harness's OWN memory section paths are used —
/// never a hand-rolled copy of the realm key scheme.
final class _AppMemoryWorkspace implements MemoryWorkspaceResolver {
  const _AppMemoryWorkspace(this.root);

  final String root;

  @override
  String contextWorkspace(final String docId) => root;
}

/// The app-side world observation fold. Constructor-injected like
/// [AppWorldTraceSource] (the same hermetic seams); [live] binds the
/// newest live services the shell registered, exactly as the other
/// debug MCP families do.
final class AppWorldObservationSource {
  AppWorldObservationSource({
    required this.world,
    required this.chat,
    HarnessMemoryTools? memory,
    String? workspace,
    this.maxMemoryActors = 64,
  })  : memory = memory ??
            HarnessMemoryTools(
              backend: _AppMemoryWorkspace(
                workspace ?? chat.world?.root ?? 'lastanswer',
              ),
              home: RealmWorld.deviceHome(),
            ),
        workspace = workspace ?? chat.world?.root ?? 'lastanswer';

  final WorldStateService world;
  final RealmChatService chat;

  /// The harness memory surface — injected in tests (a hermetic home),
  /// otherwise the realm-default section paths.
  final HarnessMemoryTools memory;

  /// The workspace key the project memory section is sealed to.
  final String workspace;

  /// Bound the per-actor memory reads; a 2000-actor world must not turn
  /// one observation into 2000 file scans.
  final int maxMemoryActors;

  /// The last sample, for a UI or a second reader that must not re-poll.
  static WorldObservation? last;

  /// The newest bound services, or null while no shell has attached one.
  static AppWorldObservationSource? get live {
    if (WorldStateService.debugInstances.isEmpty ||
        RealmChatService.debugInstances.isEmpty) {
      return null;
    }
    return AppWorldObservationSource(
      world: WorldStateService.debugInstances.last,
      chat: RealmChatService.debugInstances.last,
    );
  }

  /// Read-only sample of the live services, honest when nothing is bound.
  static Future<WorldObservation> sampleLive() async {
    final source = live;
    if (source == null) {
      final builder = WorldObservationBuilder();
      _absentAll(builder, 'no WorldStateService/RealmChatService bound');
      final observation = _finish(builder);
      last = observation;
      return observation;
    }
    return source.sample();
  }

  static WorldObservation _finish(final WorldObservationBuilder builder) =>
      builder.build(source: appObservationSource, asOf: DateTime.now().toUtc());

  static void _absentAll(
    final WorldObservationBuilder builder,
    final String reason,
  ) {
    for (final section in kAppObservationSections) {
      builder.absent(section, reason);
    }
  }

  /// A real event clock, or null. Never a fallback to "now".
  static DateTime? _clock(final Object? raw) =>
      raw is String ? DateTime.tryParse(raw) : null;

  static String _short(final Object? value, [final int max = 160]) {
    final text = value?.toString() ?? '';
    return text.length > max ? '${text.substring(0, max)}…' : text;
  }

  static String _string(final Object? value, [final String fallback = '']) =>
      value is String ? value : fallback;

  /// Folds the current projections into one observation.
  Future<WorldObservation> sample() async {
    final builder = WorldObservationBuilder();
    if (!chat.isReady) {
      builder.absent('chat/channels', 'chat service not ready');
      builder.absent('chat/dms', 'chat service not ready');
      builder.absent('chat/threads', 'chat service not ready');
      builder.absent('chat/beats', 'chat service not ready');
    }

    _foldChat(builder);
    _foldActors(builder);
    _foldTasks(builder);
    await _foldMemory(builder);
    _foldThinking(builder);
    await _foldAssets(builder);
    await _foldPermissions(builder);
    _foldHealth(builder);
    _foldSurfaces(builder);

    // One clock for the whole fold. A second build (to make every
    // promised section addressable) reuses it — no extra sample time.
    final asOf = DateTime.now().toUtc();
    var observation = builder.build(
      source: appObservationSource,
      asOf: asOf,
    );
    final present = observation.sections.map((final s) => s.name).toSet();
    final missing = [
      for (final section in kAppObservationSections)
        if (!present.contains(section)) section,
    ];
    if (missing.isNotEmpty) {
      for (final section in missing) {
        builder.absent(section, 'no records were observed in this sample');
      }
      observation = builder.build(source: appObservationSource, asOf: asOf);
    }
    last = observation;
    return observation;
  }

  // ---- chat -----------------------------------------------------------

  void _foldChat(final WorldObservationBuilder b) {
    for (final channel in chat.channels) {
      b.add(
        'chat/channels',
        ObservationRecord(
          id: 'channel:${channel.channelId}',
          section: 'chat/channels',
          kind: 'channel',
          label: channel.name,
          at: _clock(channel.createdAt),
          detail: channel.archived ? 'archived channel' : null,
          privacy: 'project',
          links: [for (final id in channel.memberIds) 'actor:$id'],
          data: <String, Object?>{
            'channelId': channel.channelId,
            'threadId': channel.threadId,
            'members': channel.memberIds,
            'archived': channel.archived,
            if (channel.icon != null) 'icon': channel.icon,
          },
        ),
      );
    }

    final human = chat.humanActorId;
    for (final thread in chat.threads) {
      final threadId = _string(thread['threadId']);
      if (threadId.isEmpty) continue;
      final participants = thread['participants'];
      final members = participants is List
          ? participants.map((final p) => '$p').toList(growable: false)
          : const <String>[];
      final row = <String, Object?>{
        'threadId': threadId,
        'topic': thread['topic'],
        'kind': thread['kind'],
        'participants': members,
        if (thread['projectId'] != null) 'projectId': thread['projectId'],
        if (thread['closed'] != null) 'closed': thread['closed'],
        if (thread['lastBeatAt'] != null) 'lastBeatAt': thread['lastBeatAt'],
        if (thread['createdAt'] != null) 'createdAt': thread['createdAt'],
      };
      final declaredDm = thread['kind'] == 'dm';
      final isDm = declaredDm ||
          (human != null && members.length == 2 && members.contains(human));
      final section = isDm ? 'chat/dms' : 'chat/threads';
      b.add(
        section,
        ObservationRecord(
          id: '${isDm ? 'dm' : 'thread'}:$threadId',
          section: section,
          kind: isDm ? 'dm' : 'thread',
          label: _string(thread['topic'], threadId),
          at: _clock(thread['createdAt']) ?? _clock(thread['lastBeatAt']),
          actorId: isDm && members.length == 2
              ? (members.first == human ? members.last : members.first)
              : null,
          detail: isDm ? null : _string(thread['kind'], 'room'),
          privacy: 'project',
          data: row,
        ),
      );
    }

    for (final link in chat.workThreads) {
      b.add(
        'chat/threads',
        ObservationRecord(
          id: 'work-thread:${link.workThreadId}',
          section: 'chat/threads',
          kind: 'work-thread',
          label: link.name,
          at: _clock(link.createdAt),
          actorId: link.createdBy.isEmpty ? null : link.createdBy,
          detail: link.projectRoot,
          privacy: 'project',
          links: ['thread:${link.parentThreadId}'],
          data: <String, Object?>{
            'workThreadId': link.workThreadId,
            'parentThreadId': link.parentThreadId,
            'projectRoot': link.projectRoot,
          },
        ),
      );
    }

    for (final beat in chat.beats) {
      final threadId = _string(beat['threadId']);
      final number = '${beat['beat'] ?? ''}';
      if (number.isEmpty) continue;
      final id = 'beat:$threadId#$number';
      final rawAttachments = beat['attachments'];
      final attachments = rawAttachments is List
          ? rawAttachments.whereType<Object?>().toList()
          : const <Object?>[];
      final text = _string(beat['text']);
      final activity = BotToolActivity.from(attachments);
      final media = mediaAttachmentsOf(
        attachments.whereType<Map<String, Object?>>().toList(),
      );
      final data = <String, Object?>{
        for (final entry in beat.entries) entry.key: entry.value,
        if (attachments.isNotEmpty) 'attachments': attachments,
        if (media.isNotEmpty)
          'media': [
            for (final item in media)
              <String, Object?>{
                'path': item.path,
                'mimeType': item.mimeType,
                'byteLength': item.byteLength,
                'revision': item.revision,
                if (item.width != null) 'width': item.width,
                if (item.height != null) 'height': item.height,
              },
          ],
      };
      final replyTo = beat['replyTo'];
      b.add(
        'chat/beats',
        ObservationRecord(
          id: id,
          section: 'chat/beats',
          kind: activity != null
              ? 'tool-activity'
              : media.isNotEmpty
              ? 'media-beat'
              : 'text',
          label: activity != null
              ? activity.oneLine
              : _short(text.isEmpty ? id : text),
          actorId: _string(beat['author']).isEmpty
              ? null
              : _string(beat['author']),
          at: _clock(beat['at']),
          detail: activity?.result ?? (text.isEmpty ? null : text),
          privacy: 'project',
          links: [
            if (threadId.isNotEmpty) 'thread:$threadId',
            if (replyTo is int) 'beat:$threadId#$replyTo',
          ],
          data: data,
        ),
      );
    }
  }

  // ---- actors ---------------------------------------------------------

  void _foldActors(final WorldObservationBuilder b) {
    for (final actor in chat.roster?.all ?? const <ActorProfile>[]) {
      b.add(
        'actors/roster',
        ObservationRecord(
          id: 'actor:${actor.actorId}',
          section: 'actors/roster',
          kind: actor.kind.name,
          label: actor.displayName,
          actorId: actor.actorId,
          detail: actor.role.isEmpty ? null : actor.role,
          privacy: 'commons',
          data: <String, Object?>{
            'actorId': actor.actorId,
            'kind': actor.kind.name,
            'brainRef': actor.brainRef,
            'role': actor.role,
            if (actor.avatar != null) 'avatar': actor.avatar,
          },
        ),
      );
    }
    for (final entry in chat.retiredRows.entries) {
      b.add(
        'actors/roster',
        ObservationRecord(
          id: 'actor-retired:${entry.key}',
          section: 'actors/roster',
          kind: 'retired',
          label: entry.value['displayName']?.toString() ?? entry.key,
          actorId: entry.key,
          at: _clock(entry.value['retiredAt']),
          detail: entry.value['retireReason']?.toString(),
          privacy: 'commons',
          data: Map<String, Object?>.from(entry.value),
        ),
      );
    }

    for (final entry in chat.botNarration.entries) {
      final narration = entry.value;
      b.add(
        'actors/presence',
        ObservationRecord(
          id: 'narration:${entry.key}',
          section: 'actors/presence',
          kind: 'narration',
          label: narration.state.name,
          actorId: entry.key,
          at: narration.since,
          detail: narration.detail,
          privacy: 'volatile',
          data: <String, Object?>{
            'state': narration.state.name,
            'since': narration.since.toIso8601String(),
            if (narration.partial != null) 'partial': narration.partial,
          },
        ),
      );
    }
    for (final entry in chat.bots?.statuses.entries ?? const <MapEntry<String, String>>[]) {
      b.add(
        'actors/presence',
        ObservationRecord(
          id: 'bot-status:${entry.key}',
          section: 'actors/presence',
          kind: 'bot-status',
          label: entry.value,
          actorId: entry.key,
          privacy: 'volatile',
          data: <String, Object?>{'status': entry.value},
        ),
      );
    }
    for (final entry in chat.acpLiveTurns.entries) {
      b.add(
        'actors/presence',
        ObservationRecord(
          id: 'acp-turn:${entry.key}',
          section: 'actors/presence',
          kind: 'acp-turn',
          label: _short(entry.value.segments.length.toString(), 32),
          actorId: entry.key,
          detail: entry.value.threadId,
          privacy: 'volatile',
          links: ['thread:${entry.value.threadId}'],
          data: <String, Object?>{
            'threadId': entry.value.threadId,
            'segments': [
              for (final segment in entry.value.segments) segment.toJson(),
            ],
          },
        ),
      );
    }
    for (final entry in world.telemetryByActor.entries) {
      final telemetry = entry.value;
      b.add(
        'actors/presence',
        ObservationRecord(
          id: 'telemetry:${telemetry.actorId}',
          section: 'actors/presence',
          kind: 'tool-loop-telemetry',
          label: '${telemetry.rounds} rounds · ${telemetry.toolCalls} calls',
          actorId: telemetry.actorId,
          at: _clock(telemetry.at),
          detail: telemetry.stalled ? 'loop_stalled' : null,
          privacy: 'project',
          data: <String, Object?>{
            'rounds': telemetry.rounds,
            'toolCalls': telemetry.toolCalls,
            'promptTokens': telemetry.promptTokens,
            'cachedTokens': telemetry.cachedTokens,
            'completionTokens': telemetry.completionTokens,
            'promptChars': telemetry.promptChars,
            'appliedWrites': telemetry.appliedWrites,
            'cacheHitRate': telemetry.cacheHitRate,
            if (telemetry.escalatedFrom != null)
              'escalatedFrom': telemetry.escalatedFrom,
          },
        ),
      );
    }
  }

  // ---- tasks ----------------------------------------------------------

  void _foldTasks(final WorldObservationBuilder b) {
    for (final item in world.workItems) {
      b.add(
        'tasks/work',
        ObservationRecord(
          id: 'work:${item.itemId}',
          section: 'tasks/work',
          kind: item.kind,
          label: item.title ?? item.firstLine ?? item.itemId,
          actorId: item.owner ?? item.actorId,
          at: _clock(item.updatedAt) ?? _clock(item.createdAt),
          detail: item.statusReason ?? item.status,
          privacy: 'project',
          links: [
            if (item.threadId.isNotEmpty) 'thread:${item.threadId}',
            for (final taskId in item.attempts) 'task:$taskId',
            for (final parent in item.parentId == null
                ? const <String>[]
                : <String>[item.parentId!])
              'work:$parent',
          ],
          data: <String, Object?>{
            'itemId': item.itemId,
            'threadId': item.threadId,
            'kind': item.kind,
            'status': item.status,
            'acceptance': item.acceptance,
            'acceptanceState': item.acceptanceState,
            'wish': item.wish,
            'attempts': item.attempts,
            'addressees': item.addressees,
            if (item.projectId != null) 'projectId': item.projectId,
            if (item.visibility != null) 'visibility': item.visibility,
            if (item.createdAt != null) 'createdAt': item.createdAt,
            if (item.updatedAt != null) 'updatedAt': item.updatedAt,
          },
        ),
      );
    }
    for (final task in world.tasks) {
      b.add(
        'tasks/work',
        ObservationRecord(
          id: 'task:${task.taskId}',
          section: 'tasks/work',
          kind: 'task',
          label: task.summary ?? task.task,
          actorId: task.actorId ?? (task.addressees.isEmpty ? null : task.addressees.first),
          at: _clock(task.at),
          detail: task.state,
          privacy: 'project',
          links: [for (final id in task.addressees) 'actor:$id'],
          data: <String, Object?>{
            'taskId': task.taskId,
            'state': task.state,
            'task': task.task,
            'terminal': task.terminal,
            'addressees': task.addressees,
            if (task.modelId != null) 'modelId': task.modelId,
            if (task.projectId != null) 'projectId': task.projectId,
            if (task.visibility != null) 'visibility': task.visibility,
            if (task.cancelRequested) 'cancelRequested': true,
          },
        ),
      );
      b.add(
        'tasks/detail',
        ObservationRecord(
          id: 'task-detail:${task.taskId}',
          section: 'tasks/detail',
          kind: 'task-detail',
          label: _short(task.task),
          actorId: task.actorId,
          at: _clock(task.at),
          detail: task.summary,
          privacy: 'project',
          links: ['task:${task.taskId}'],
          data: <String, Object?>{
            'taskId': task.taskId,
            'state': task.state,
            'summary': task.summary,
          },
        ),
      );
    }
    for (final verdict in world.verdicts) {
      b.add(
        'tasks/detail',
        ObservationRecord(
          id: 'verdict:${verdict.id}',
          section: 'tasks/detail',
          kind: 'verdict',
          label: verdict.line,
          at: _clock(verdict.at),
          detail: verdict.state,
          privacy: 'project',
          links: ['task:${verdict.id}'],
          data: <String, Object?>{
            'id': verdict.id,
            'state': verdict.state,
            if (verdict.spend != null) 'spend': verdict.spend,
          },
        ),
      );
    }
  }

  // ---- memory ---------------------------------------------------------

  Future<void> _foldMemory(final WorldObservationBuilder b) async {
    final actorIds = <String>{
      if (chat.humanActorId != null) chat.humanActorId!,
      for (final actor in chat.roster?.all ?? const <ActorProfile>[])
        actor.actorId,
      for (final entry in chat.botNarration.entries) entry.key,
    }.toList()..sort();
    final bounded = actorIds.take(maxMemoryActors).toList();
    if (actorIds.length > bounded.length) {
      b.absent(
        'memory/actor',
        '${actorIds.length - bounded.length} actor log(s) beyond the '
        '$maxMemoryActors-read bound were not sampled',
      );
    }

    for (final actorId in bounded) {
      await _memorySection(
        b,
        section: 'memory/actor',
        scope: 'actor',
        actorId: actorId,
      );
    }
    await _memorySection(
      b,
      section: 'memory/project',
      scope: null,
      actorId: chat.humanActorId ?? '',
    );
    await _memorySection(
      b,
      section: 'memory/commons',
      scope: 'commons',
      actorId: chat.humanActorId ?? '',
    );
  }

  /// The harness's OWN recent-section projection is the reader: its
  /// `#id yyyy-mm-dd …` lines are the only source of memory ids/clocks.
  Future<void> _memorySection(
    final WorldObservationBuilder b, {
    required final String section,
    required final String? scope,
    required final String actorId,
  }) async {
    final privacy = switch (scope) {
      'actor' => 'actor',
      'commons' => 'commons',
      _ => 'project',
    };
    try {
      final result = await memory.recentSection(
        docId: workspace,
        actorId: actorId,
        scope: scope,
        maxLines: 64,
      );
      if (result['ok'] != true) {
        b.absent(
          section,
          'harness memory ${scope ?? 'project'} refused: '
          '${result['bounce'] ?? result['message'] ?? 'unknown'}',
        );
        return;
      }
      final lines = result['lines'];
      if (lines is! List) {
        b.absent(section, 'harness memory ${scope ?? 'project'} returned no lines');
        return;
      }
      final matched = <String>[];
      for (final raw in lines) {
        final line = '$raw';
        final match = RegExp(
          r'^#(\d+)(?:\s+(\d{4}-\d{2}-\d{2}))?\s+(.*)$',
        ).firstMatch(line);
        if (match == null) continue;
        final beatId = match.group(1)!;
        final id = 'memory:${scope ?? 'project'}:$beatId${scope == 'actor' ? ':$actorId' : ''}';
        final body = match.group(3) ?? '';
        matched.add(id);
        b.add(
          section,
          ObservationRecord(
            id: id,
            section: section,
            kind: scope == 'actor' ? 'memory-note' : 'memory-shared-note',
            label: _short(body),
            actorId: scope == 'actor' ? actorId : null,
            at: _clock(match.group(2)),
            detail: line,
            privacy: privacy,
            data: <String, Object?>{
              'scope': scope ?? 'project',
              'beatId': int.tryParse(beatId) ?? beatId,
              'line': line,
            },
          ),
        );
      }
      if (scope != 'actor') {
        b.absent(
          section,
          'recentSection does not project a per-beat author; '
          'attribution is the section scope, not a guessed actor id',
        );
      }
      if (matched.isEmpty) {
        b.absent(
          section,
          'no readable memory lines in ${scope ?? 'project'} section',
        );
      }
    } on Object catch (error) {
      b.absent(
        section,
        'harness memory ${scope ?? 'project'} unreadable: $error',
      );
    }
  }

  // ---- thinking -------------------------------------------------------

  void _foldThinking(final WorldObservationBuilder b) {
    // Narration is duplicated here (under a volatile privacy tag) so the
    // thinking lens reads one section, not two.
    for (final entry in chat.botNarration.entries) {
      final n = entry.value;
      b.add(
        'thinking/narration',
        ObservationRecord(
          id: 'thinking:${entry.key}',
          section: 'thinking/narration',
          kind: 'narration-state',
          label: n.state.name,
          actorId: entry.key,
          at: n.since,
          detail: n.detail,
          privacy: 'volatile',
          data: <String, Object?>{
            'state': n.state.name,
            'detail': n.detail,
            'since': n.since.toIso8601String(),
            if (n.partial != null) 'partial': n.partial,
          },
        ),
      );
    }

    final packet = RealmBotHost.lastDispatchPacket;
    if (packet == null) {
      b.absent(
        'thinking/narration',
        'RealmBotHost.lastDispatchPacket not sampled yet',
      );
      b.absent(
        'thinking/narration',
        'ContextPlan fields not recorded (no dispatch yet): headTokens, '
        'transcriptTokens, resultBudgetChars, windowBeats, compressed, '
        'omittedBeats, imageParts',
      );
      return;
    }
    final data = <String, Object?>{...packet};
    final packetActor = packet['actor'];
    final packetThreadId = packet['threadId'];
    final contextKeys = const <String>[
      'windowTokens',
      'headTokens',
      'transcriptTokens',
      'totalTokensEst',
      'resultBudgetChars',
      'windowBeats',
      'compressed',
      'omittedBeats',
      'imageParts',
    ];
    final missing = [
      for (final key in contextKeys)
        if (!data.containsKey(key)) key,
    ];
    if (missing.isNotEmpty) {
      b.absent(
        'thinking/narration',
        'ContextPlan fields not recorded on lastDispatchPacket: '
        '${missing.join(', ')}',
      );
    }
    b.add(
      'thinking/narration',
      ObservationRecord(
        id: 'dispatch:last',
        section: 'thinking/narration',
        kind: 'dispatch-packet',
        label: 'last dispatch',
        actorId: packetActor is String ? packetActor : null,
        at: _clock(packet['at']),
        detail: _short(packet['cleaned']),
        privacy: 'volatile',
        links: [
          if (packetThreadId is String && packetThreadId.isNotEmpty)
            'thread:$packetThreadId',
        ],
        data: data,
      ),
    );
  }

  // ---- assets ---------------------------------------------------------

  Future<void> _foldAssets(final WorldObservationBuilder b) async {
    // Chat media: the durable media-v1 entries on beats are the observable
    // half of the RealmChatMedia plane (the share service itself keeps no
    // static registry of picks).
    for (final beat in chat.beats) {
      final raw = beat['attachments'];
      if (raw is! List) continue;
      final media = mediaAttachmentsOf(
        raw.whereType<Map<String, Object?>>().toList(),
      );
      for (final item in media) {
        b.add(
          'assets',
          ObservationRecord(
            id: 'asset:chat:${item.revision}',
            section: 'assets',
            kind: 'chat-media',
            label: item.path,
            actorId: _string(beat['author']).isEmpty
                ? null
                : _string(beat['author']),
            at: _clock(beat['at']),
            detail: '${item.mimeType} · ${item.byteLength} bytes',
            privacy: 'project',
            links: [
              'beat:${_string(beat['threadId'])}#${beat['beat']}',
            ],
            data: <String, Object?>{
              'path': item.path,
              'mimeType': item.mimeType,
              'byteLength': item.byteLength,
              'revision': item.revision,
              if (item.width != null) 'width': item.width,
              if (item.height != null) 'height': item.height,
              if (item.alt != null) 'alt': item.alt,
            },
          ),
        );
      }
    }
    b.absent(
      'assets',
      'RealmChatMediaShare keeps no static registry; only media that '
      'landed in a durable beat is observable',
    );

    try {
      final facts = await local_assets.gatherLocalAssetFacts();
      for (final fact in facts.facts) {
        b.add(
          'assets',
          ObservationRecord(
            id: fact.id,
            section: 'assets',
            kind: fact.data['plane'] as String? ?? 'asset',
            label: fact.label,
            at: fact.at,
            detail: fact.detail,
            privacy: 'project',
            data: fact.data,
          ),
        );
      }
      for (final absence in facts.absences) {
        b.absent('assets', absence);
      }
    } on Object catch (error) {
      b.absent('assets', 'local asset plane unreadable: $error');
    }
  }

  // ---- permissions ----------------------------------------------------

  Future<void> _foldPermissions(final WorldObservationBuilder b) async {
    for (final permission in world.permissions) {
      b.add(
        'permissions/grants',
        ObservationRecord(
          id: 'permission:${permission.sessionId}',
          section: 'permissions/grants',
          kind: 'permission',
          label: permission.title,
          actorId: permission.actorId,
          at: _clock(permission.since),
          detail: permission.kind,
          privacy: 'project',
          links: ['session:${permission.sessionId}'],
          data: <String, Object?>{
            'sessionId': permission.sessionId,
            'kind': permission.kind,
            if (permission.diff != null) 'hasDiff': true,
          },
        ),
      );
    }

    final worldStore = chat.world;
    if (worldStore == null) {
      b.absent(
        'permissions/grants',
        'durable project grants unreadable: no world store is open',
      );
      return;
    }
    try {
      for (final actorId in <String>{
        if (chat.humanActorId != null) chat.humanActorId!,
        for (final actor in chat.roster?.all ?? const <ActorProfile>[])
          actor.actorId,
      }) {
        final grants = await chat.listGrants(actorId);
        for (final project in grants) {
          b.add(
            'permissions/grants',
            ObservationRecord(
              id: 'grant:$actorId:$project',
              section: 'permissions/grants',
              kind: 'grant',
              label: project,
              actorId: actorId,
              privacy: 'project',
              data: <String, Object?>{'project': project},
            ),
          );
        }
      }
      for (final row in await chat.pendingAccessRequests()) {
        final id = _string(row['id'], _string(row['projectId'], 'request'));
        b.add(
          'permissions/grants',
          ObservationRecord(
            id: 'access-request:$id',
            section: 'permissions/grants',
            kind: 'access-request',
            label: _string(row['projectId'], id),
            actorId: row['actor'] as String?,
            at: _clock(row['at']),
            privacy: 'project',
            data: Map<String, Object?>.from(row),
          ),
        );
      }
    } on Object catch (error) {
      b.absent('permissions/grants', 'grant read failed: $error');
    }
  }

  // ---- health / surfaces ----------------------------------------------

  void _foldHealth(final WorldObservationBuilder b) {
    final health = world.queueHealth;
    final executor = world.executor;
    final data = <String, Object?>{
      'daemonLive': world.daemonLive,
      'daemonPid': world.daemonPid,
      'daemonStartedAt': world.daemonStartedAt,
      'daemonBinaryStale': world.daemonBinaryStale,
      'worldHome': world.worldHome,
      'harnessRoot': world.harnessRoot,
      'executorLive': executor.live,
      'executor': <String, Object?>{
        'live': executor.live,
        if (executor.schedulerId != null) 'schedulerId': executor.schedulerId,
        if (executor.pid != null) 'pid': executor.pid,
        if (executor.since != null) 'since': executor.since,
        if (executor.updatedAt != null) 'updatedAt': executor.updatedAt,
        if (executor.reason != null) 'reason': executor.reason,
      },
      'armState': '${world.armState}',
      'armError': world.armError,
      'armFindings': world.armFindings,
      'agentsMode': world.agentsMode.wireName,
      'agentsWaitReason': world.agentsWaitReason,
      'agentsUnsupported': world.agentsUnsupported,
      'configRootOverride': world.configRootOverride,
      'paletteConfigPath': world.paletteConfigPath,
      'paletteAbsence': world.paletteAbsence,
      'selectedRungId': world.selectedRungId,
      'running': health.running,
      'queued': health.queued,
      'waitingOnYou': health.waitingOnYou,
      'chatReady': chat.isReady,
      'chatError': chat.error,
    };
    final palette = world.palette;
    if (palette != null) {
      data['palette'] = <String, Object?>{
        'providers': [
          for (final provider in palette.providers.values)
            <String, Object?>{
              'id': provider.id,
              'transport': provider.transport.wireName,
              if (provider.baseUrl != null) 'baseUrl': provider.baseUrl,
              if (provider.credentialEnv != null)
                'credentialEnv': provider.credentialEnv,
            },
        ],
        'cast': [
          for (final entry in palette.cast)
            <String, Object?>{
              'id': entry.id,
              'role': entry.role,
              'primary': entry.primary,
              'builtin': entry.builtin,
              if (entry.provider != null) 'provider': entry.provider,
              if (entry.model != null) 'model': entry.model,
            },
        ],
        'policyOrder': palette.policyOrder,
      };
    } else {
      b.absent('world/health', 'no model palette declared in the config chain');
    }
    b.add(
      'world/health',
      ObservationRecord(
        id: 'health:app-world',
        section: 'world/health',
        kind: 'health',
        label: world.daemonLive ? 'daemon live' : 'daemon resting',
        at: _clock(world.daemonStartedAt) ?? _clock(executor.since),
        detail: world.armError ?? executor.reason,
        privacy: 'project',
        data: data,
      ),
    );
  }

  void _foldSurfaces(final WorldObservationBuilder b) {
    void surface({
      required final String id,
      required final String label,
      required final String kind,
      final String? detail,
      final Map<String, Object?> data = const <String, Object?>{},
    }) {
      b.add(
        'ui/surfaces',
        ObservationRecord(
          id: id,
          section: 'ui/surfaces',
          kind: kind,
          label: label,
          detail: detail,
          privacy: 'volatile',
          data: data,
        ),
      );
    }

    final shell = ShellDebugBridge.instance;
    if (shell != null) {
      try {
        surface(
          id: 'surface:shell',
          label: 'app shell',
          kind: 'shell',
          data: shell.state(),
        );
      } on Object catch (error) {
        b.absent('ui/surfaces', 'shell projection unreadable: $error');
      }
    } else {
      b.absent('ui/surfaces', 'no AppShell bridge mounted');
    }

    final doc = AgentDocSurface.debugState;
    if (doc != null) {
      surface(
        id: 'surface:doc:${doc.docId}',
        label: doc.docId,
        kind: 'doc',
        detail: doc.backend,
        data: <String, Object?>{
          'docId': doc.docId,
          'workspaces': doc.workspaces,
          'backend': doc.backend,
          'runtimeProfile': doc.runtimeProfile,
          'running': doc.running,
          'turnCount': doc.turnCount,
          'viewer': doc.viewer,
          if (doc.verdict != null) 'verdict': doc.verdict,
        },
      );
    } else {
      b.absent('ui/surfaces', 'no open agent doc debug state');
    }

    final pane = WorldInspectorPane.lastProjection;
    if (pane != null) {
      surface(
        id: 'surface:inspector',
        label: 'world inspector',
        kind: 'inspector',
        detail: pane.summary,
        data: pane.toJson(),
      );
    } else {
      b.absent('ui/surfaces', 'no world inspector projection sampled');
    }

    final workbenches = WorkbenchScreen.endpoints;
    if (workbenches.isEmpty) {
      b.absent('ui/surfaces', 'no workbench viewer mounted');
    }
    for (final entry in workbenches.entries) {
      try {
        final state = entry.value.state();
        surface(
          id: 'surface:workbench:${entry.key}',
          label: _string(state['project'], entry.key),
          kind: 'workbench',
          data: state,
        );
      } on Object catch (error) {
        b.absent('ui/surfaces', 'workbench ${entry.key} unreadable: $error');
      }
    }

    final browsers = BrowserWindows.states;
    if (browsers.isEmpty) {
      b.absent('ui/surfaces', 'no browser window mounted');
    }
    for (final state in browsers) {
      final id = _string(state['windowId']);
      surface(
        id: 'surface:browser:$id',
        label: _string(state['title'], id),
        kind: 'browser',
        detail: state['url']?.toString(),
        data: state,
      );
    }
  }
}
