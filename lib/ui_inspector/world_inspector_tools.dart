import 'dart:convert';

import 'package:lastanswer/data_journal/bot_tool_activity.dart';
import 'package:lastanswer/data_journal/realm_bot_host.dart';
import 'package:lastanswer/data_journal/realm_chat_service.dart';
import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/external_worlds_stub.dart'
    if (dart.library.io) 'package:lastanswer/ui_inspector/external_worlds_io.dart'
    as external_worlds;
import 'package:lastanswer/ui_inspector/scripted_session_handle.dart';
import 'package:lastanswer/ui_inspector/world_conversation_view.dart';
import 'package:lastanswer/ui_inspector/world_inspector_pane.dart';
import 'package:mcp_toolkit/mcp_toolkit.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

/// Debug/profile MCP entries for the world inspector pane (registered in
/// `main.dart` inside `assert(() {})`, next to the doc and storage
/// entries) — headless drivers and agents read and seed the SAME pane the
/// human sees (product DESIGN §5: one state, many projections; §8: the
/// debugState projection is the agent contract).
///
/// - `world_inspector_state` — the live world observability read (the
///   inspector tab's own services) plus any paired agent-doc sessions.
/// - `world_inspector_seed` — registers [seedScriptedSessions] into the
///   session registry (kind `test`) and focuses the worker. SCRIPTED
///   FIXTURE, debug builds only: the output says so, and pane/verb output
///   never reads a seeded session as a live run (DESIGN §6).
Set<AgentCallEntry> worldInspectorMcpEntries() => {
  mcpToolkitTool(
    handler: (final parameters) async {
      final view = WorldConversationView.active;
      if (view == null) {
        final ambiguous = WorldConversationView.currentViewCount > 1;
        return MCPCallResult(
          message: ambiguous
              ? 'More than one current world conversation'
              : 'No current world conversation is open',
          parameters: {
            'ok': false,
            'bounce': ambiguous
                ? 'world_conversation_ambiguous'
                : 'world_conversation_not_open',
            'mountedViews': WorldConversationView.mountedViewCount,
            'currentViews': WorldConversationView.currentViewCount,
          },
        );
      }
      final operation = parameters['op'] ?? 'state';
      try {
        Map<String, Object?>? receipt;
        if (operation == 'send') {
          receipt = await view.send(
            parameters['text']!,
            conversation: parameters['conversation'],
          );
        } else if (operation == 'reconnect') {
          await view.connect();
        } else if (operation == 'authorize' || operation == 'revoke') {
          final paths = jsonDecode(parameters['paths'] ?? 'null');
          final duration = int.tryParse(parameters['durationSeconds'] ?? '');
          if (paths is! List ||
              paths.any((path) => path is! String) ||
              duration == null ||
              parameters['taskId'] == null ||
              parameters['recipientActor'] == null) {
            throw StateError(
              'taskId, recipientActor, paths and durationSeconds are required',
            );
          }
          receipt = await view.taskConsent(
            taskId: parameters['taskId']!,
            recipientActor: parameters['recipientActor']!,
            paths: paths.cast<String>(),
            durationSeconds: duration,
            revoke: operation == 'revoke',
          );
        } else if (operation != 'state') {
          throw StateError('unknown_world_conversation_operation');
        }
        return MCPCallResult(
          message: 'Human world conversation',
          parameters: {'ok': true, ...view.projection, 'receipt': ?receipt},
        );
      } on Object catch (error) {
        return MCPCallResult(
          message: '$error',
          parameters: {...view.projection, 'ok': false, 'error': '$error'},
        );
      }
    },
    definition: MCPToolDefinition(
      name: 'world_conversation',
      description:
          'Read, send, reconnect, authorize or revoke a bounded task on the '
          'selected existing harness world. Same visible human actions; '
          'authorization takes effect only through the owner receipt.',
      inputSchema: ObjectSchema.fromMap({
        'type': 'object',
        'properties': {
          'op': {
            'type': 'string',
            'enum': ['state', 'send', 'reconnect', 'authorize', 'revoke'],
          },
          'text': {'type': 'string'},
          'conversation': {'type': 'string'},
          'taskId': {'type': 'string'},
          'recipientActor': {'type': 'string'},
          'paths': {
            'type': 'array',
            'items': {'type': 'string'},
            'minItems': 1,
          },
          'durationSeconds': {'type': 'integer', 'minimum': 1, 'maximum': 3600},
        },
      }),
    ),
  ),
  mcpToolkitTool(
    handler: (final parameters) {
      final sessions = [
        for (final entry in HarnessSessionRegistry.instance.sessions.entries)
          {'id': entry.key, ...entry.value.state.toJson()},
      ];
      // The tab is the FULL pane again, now fed by the app's own world
      // trace source. Report BOTH its headless projection (needs, sample,
      // rule) and the live service facts that back the bands.
      final world = WorldStateService.debugInstances.isEmpty
          ? null
          : WorldStateService.debugInstances.last;
      final chat = RealmChatService.debugInstances.isEmpty
          ? null
          : RealmChatService.debugInstances.last;
      final observability = <String, Object?>{
        'worldPresent': world != null,
        'chatPresent': chat != null,
        if (world != null) ...{
          'daemonLive': world.daemonLive,
          'executorLive': world.executorLive,
          'armState': '${world.armState}',
          'openWorkItems': world.openWorkItems.length,
          'tasks': world.tasks.length,
          'verdicts': world.verdicts.length,
          'telemetry': [
            for (final item in world.telemetryByActor.values)
              {
                'actor': item.actorId,
                'rounds': item.rounds,
                'toolCalls': item.toolCalls,
                'cachedTokens': item.cachedTokens,
                'promptTokens': item.promptTokens,
              },
          ],
        },
        if (chat != null) ...{
          'narrations': [
            for (final entry in chat.botNarration.entries)
              {'actor': entry.key, 'status': entry.value.statusLine},
          ],
          'toolActivity': [
            for (final beat in chat.beats)
              if (BotToolActivity.from(
                    beat['attachments'] as List? ?? const <Object?>[],
                  )
                  case final activity?)
                {
                  'beat': beat['beat'],
                  'tool': activity.tool,
                  'result': activity.result,
                },
          ],
        },
      };
      final projection = WorldInspectorPane.lastProjection;
      return MCPCallResult(
        message:
            'World inspector: ${projection?.summary ?? 'no sampled pane'} — '
            'live world observability '
            '${world == null ? '(no shell service bound)' : 'bound'}; '
            '${sessions.length} paired agent-doc session(s).',
        parameters: {
          'ok': projection != null || world != null || sessions.isNotEmpty,
          if (projection != null) ...projection.toJson(),
          'external': WorldInspectorPane.externalOverride.value != null,
          'observability': observability,
          'lastDispatch': RealmBotHost.lastDispatchPacket,
          'sessions': sessions,
        },
      );
    },
    definition: MCPToolDefinition(
      name: 'world_inspector_state',
      description:
          'Read the live world observability the inspector tab shows: '
          'daemon/executor/arm, work items, verdicts, actor narrations, '
          'loop telemetry and durable tool activity, plus any paired '
          'agent-doc sessions in the registry. Same services the human '
          'sees — never a widget scrape.',
      inputSchema: ObjectSchema.fromMap(_emptySchema()),
    ),
  ),
  mcpToolkitTool(
    handler: (final parameters) async {
      // ATTACH to an external harness world (the daemon a ZCode/Codex
      // seat spawned): manifest scan → PAIRED registry (ADR 0072) →
      // http facade only. Read-only by
      // construction — the pane lists no verbs for an external source;
      // operation rides the client's own ecsaid MCP seat (ADR 0040).
      final rawWorldId = parameters['worldId'];
      final worldId = rawWorldId is String ? rawWorldId : null;
      if (parameters['participate'] == 'true') {
        final pane = WorldInspectorPane.debugSurface;
        final result = pane == null || worldId == null
            ? {'ok': false, 'bounce': 'choose_world_in_open_document'}
            : await pane.attachWorld(worldId);
        return MCPCallResult(
          message: 'Connect the human document to a world',
          parameters: result,
        );
      }
      final source = await WorldInspectorPane.resolveExternal(worldId: worldId);
      if (source == null) {
        WorldInspectorPane.externalOverride.value = null;
        final live = [
          for (final m in external_worlds.liveWorlds())
            {'worldId': m.worldId, 'workspace': m.workspace},
        ];
        final paired = await external_worlds.pairedWorldsJson();
        return MCPCallResult(
          message:
              'No attachable external world. Live manifests: $live. '
              'Paired worlds (ADR 0072): $paired. An attach needs the '
              "daemon's http facade — arm it with "
              'HARNESS_SERVE_PORT=<port> on the seat wrapper '
              '(ecsaid --serve; HARNESS_SERVE_BIND=lan for a paired '
              'device). Spawning a new daemon is never an attach. '
              'Read-only either way.',
          parameters: {'ok': false, 'live': live, 'paired': paired},
        );
      }
      WorldInspectorPane.externalOverride.value = source;
      return MCPCallResult(
        message:
            'Attached the world inspector to the external harness '
            'world (http facade, read-only). The pane re-samples within '
            '~$_pollMs ms; world_inspector_attach with worldId absent '
            're-scans; set externalOverride to null to detach (verb: '
            'world_inspector_detach).',
        parameters: {'ok': true, 'external': true},
      );
    },
    definition: MCPToolDefinition(
      name: 'world_inspector_attach',
      description:
          'DEBUG ONLY — point the world inspector pane at an EXTERNAL '
          'harness world (the ecsaid daemon a ZCode/Codex seat spawned): '
          'scans ~/.xsoulspace/worlds manifests and attaches through the '
          'http serve facade (arg: worldId, optional). Read-only — no '
          'daemon is spawned and no verb executes externally. Needs the '
          'facade armed (HARNESS_SERVE_PORT on the seat wrapper).',
      inputSchema: ObjectSchema.fromMap({
        'type': 'object',
        'properties': {
          'worldId': {'type': 'string'},
          'participate': {'type': 'boolean'},
        },
      }),
    ),
  ),
  mcpToolkitTool(
    handler: (final parameters) {
      WorldInspectorPane.externalOverride.value = null;
      return MCPCallResult(
        message:
            'Detached — the pane samples the in-process registry '
            'again within ~$_pollMs ms.',
        parameters: {'ok': true, 'external': false},
      );
    },
    definition: MCPToolDefinition(
      name: 'world_inspector_detach',
      description:
          'DEBUG ONLY — detach the world inspector pane from an external '
          'harness world and return to the in-process session registry.',
      inputSchema: ObjectSchema.fromMap(_emptySchema()),
    ),
  ),
  mcpToolkitTool(
    handler: (final parameters) async {
      // ADR 0072 §5 — the PHONE side of the seat rung: reads the paired
      // registry (the announcement the signed pairing carried), requests
      // the seat in-app, and drives agent_doc_state over the channel.
      // DEBUG ONLY (the toolkit is a VM-service debug channel).
      // Args win; absent → the paired registry's first world answers
      // (host/port/token from the SIGNED announcement).
      final rawHost = parameters['host'];
      final rawPort = parameters['port'];
      final rawToken = parameters['token'];
      String? host = rawHost is String ? rawHost : null;
      // Switch-case promotion (the ternary form fights this analyzer
      // across the dynamic map boundary — measured).
      int? port = rawPort == null ? null : int.tryParse(rawPort);
      String? token = rawToken is String ? rawToken : null;
      if (host == null || port == null || (token == null || token.isEmpty)) {
        final paired = await external_worlds.pairedWorldsJson();
        if (paired.isEmpty) {
          return MCPCallResult(
            message:
                'No paired worlds — pair first (storage_mesh_pairing_code '
                'on the host, storage_mesh_accept_pairing here).',
            parameters: {'ok': false, 'paired': paired},
          );
        }
        final world = paired.first;
        // The announcement shape: {worldId, endpoint, token, seatWs?}.
        final seatWs = world['seatWs'];
        final t = world['token'];
        if (seatWs is! String || seatWs.isEmpty || t is! String || t.isEmpty) {
          return MCPCallResult(
            message:
                'The paired world announces no usable seat channel — arm '
                'the daemon with --seat-ws (ADR 0072 §5).',
            parameters: {'ok': false, 'paired': paired},
          );
        }
        final uri = Uri.tryParse(seatWs);
        if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
          return MCPCallResult(
            message: 'Bad seatWs endpoint in the announcement: $seatWs',
            parameters: {'ok': false},
          );
        }
        host = uri.host;
        port = uri.port;
        token = t;
      }
      final seatHost = host;
      final seatPort = port;
      final seatToken = token;
      if (seatHost.isEmpty || seatPort <= 0 || seatToken.isEmpty) {
        return MCPCallResult(
          message: 'Seat endpoint incomplete after resolution.',
          parameters: {'ok': false},
        );
      }
      final rawActor = parameters['actor'];
      final actor = rawActor is String ? rawActor : 'phone-1';
      final client = HarnessSeatWsClient(
        host: seatHost,
        port: seatPort,
        token: seatToken,
      );
      try {
        final seat = await client
            .requestSeat(actor: actor)
            .timeout(const Duration(seconds: 15));
        final state = await client
            .callTool('agent_doc_state', <String, Object?>{})
            .timeout(const Duration(seconds: 30));
        return MCPCallResult(
          message:
              'Seat granted (allowlist: ${seat.tools.toList()..sort()}); '
              'agent_doc_state over the seat channel: '
              'ok=${state['ok']} docId=${state['docId']}.',
          parameters: {
            'ok': true,
            'allowlist': seat.tools.toList()..sort(),
            'state': state,
          },
        );
      } on Object catch (e) {
        return MCPCallResult(
          message: 'Seat channel failed: ${e.toString().split('\n').first}',
          parameters: {'ok': false},
        );
      }
    },
    definition: MCPToolDefinition(
      name: 'world_inspector_seat_probe',
      description:
          'DEBUG ONLY — the paired-device seat rung (ADR 0072 §5): '
          "request this device's seat from the host seat channel and "
          'drive agent_doc_state over it. Args optional when a paired '
          'world is announced: host, port, token, actor.',
      inputSchema: ObjectSchema.fromMap({
        'type': 'object',
        'properties': {
          'host': {'type': 'string'},
          'port': {'type': 'integer'},
          'token': {'type': 'string'},
          'actor': {'type': 'string'},
        },
      }),
    ),
  ),
  mcpToolkitTool(
    handler: (final parameters) {
      final registry = HarnessSessionRegistry.instance;
      final seeded = seedScriptedSessions();
      for (final entry in registry.sessions.entries) {
        if (entry.key.startsWith('seed-')) {
          registry.unregister(entry.key, entry.value);
        }
      }
      for (final entry in seeded.entries) {
        registry.register(entry.key, entry.value);
      }
      registry.focused = 'seed-worker';
      return MCPCallResult(
        message:
            'Seeded ${seeded.length} scripted sessions '
            '(${seeded.keys.join(', ')}) and focused seed-worker. '
            'Scripted fixture — no real actors ran; the world inspector '
            'pane samples them within ~$_pollMs ms.',
        parameters: {
          'ok': true,
          'seeded': [
            for (final entry in seeded.entries)
              {
                'id': entry.key,
                'running': entry.value.state.running,
                'beats': entry.value.state.beats.length,
                'pendingPermission': entry.value.state.pendingPermissionTitle,
              },
          ],
        },
      );
    },
    definition: MCPToolDefinition(
      name: 'world_inspector_seed',
      description:
          'DEBUG ONLY — replace the seed- session fixtures with the '
          'deterministic scripted pair (a RUNNING worker with a tool-beat '
          'trail; an idle planner with verdict/spend and a pending '
          'permission) and focus the worker, so the world inspector pane '
          'and its bands can be exercised without a provider or daemon. '
          'Never reads as a live run.',
      inputSchema: ObjectSchema.fromMap(_emptySchema()),
    ),
  ),
};

const int _pollMs = 500;

Map<String, Object?> _emptySchema() => {
  'type': 'object',
  'properties': <String, Object?>{},
};
