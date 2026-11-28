/// The ONE read surface for the whole app world, plus a deliberately
/// UNARMED write shape.
///
/// `world_observe` is ALWAYS available (registered outside the assert gate
/// in `bootstrap.dart`) because a release user and a release driver both
/// deserve to read their own world. It never mutates anything.
///
/// `world_act` is the honest placeholder for a write surface: it answers
/// `world_act_not_armed` unless the harness-owned config document
/// explicitly arms the `world_act` key, and even then it does NOT invent a
/// new write authority — there is no executor registered behind it. A
/// `dryRun` echoes verb + id without touching the world. Registered inside
/// the assert gate (debug/profile only).
library;

import 'package:lastanswer/data_journal/world_state_service.dart';
import 'package:lastanswer/ui_inspector/app_world_observation.dart';
import 'package:mcp_toolkit/mcp_toolkit.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';

/// The harness-config key that must explicitly arm a write attempt. The
/// config stays harness-owned (propose/apply door); this app only reads.
const String worldActConfigKey = 'world_act';

Set<AgentCallEntry> worldObserveMcpEntries() => {_observe()};
Set<AgentCallEntry> worldActMcpEntries() => {_act()};

Map<String, Object?> _fail(final String error, final String hint) =>
    <String, Object?>{'ok': false, 'error': error, 'hint': hint};

AgentCallEntry _observe() => mcpToolkitTool(
  handler: (final parameters) async {
    try {
      // The bridge stringifies every argument; invokeDirect keeps the
      // Dart type. Both spellings must read the same.
      final Object? rawLimit = parameters['limit'];
      final limit = rawLimit is int
          ? rawLimit
          : rawLimit == null
          ? null
          : int.tryParse('$rawLimit');
      DateTime? since;
      final rawSince = parameters['since'];
      if (rawSince is String && rawSince.isNotEmpty) {
        since = DateTime.tryParse(rawSince);
        if (since == null) {
          return MCPCallResult(
            message: 'world_observe refused: invalid_since',
            parameters: _fail(
              'invalid_since',
              'since must be an ISO-8601 timestamp',
            ),
          );
        }
      }
      final observation = await AppWorldObservationSource.sampleLive();
      final result = queryObservation(
        observation,
        section: parameters['section'],
        query: parameters['query'],
        since: since,
        limit: limit ?? 64,
        cursor: parameters['cursor'],
      );
      return MCPCallResult(
        message:
            '${result.sections.length} observation section(s) from '
            '${result.source} at ${result.asOf.toIso8601String()}.',
        parameters: <String, Object?>{'ok': true, ...result.toJson()},
      );
    } on Object catch (error) {
      return MCPCallResult(
        message: 'world_observe failed: $error',
        parameters: _fail('exception', '$error'),
      );
    }
  },
  definition: MCPToolDefinition(
    name: 'world_observe',
    description:
        'Read the whole observable app world as the harness read model: '
        'chat, actors, tasks, all three memory sections (attributed), '
        'thinking/narration, assets, grants, health and UI surfaces. '
        'Read-only and available in release. Optional section, query, '
        'since, limit and cursor page the ONE observation.',
    inputSchema: ObjectSchema.fromMap(<String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'section': <String, dynamic>{
          'type': 'string',
          'description': 'One section name (e.g. memory/actor).',
        },
        'query': <String, dynamic>{
          'type': 'string',
          'description': 'Case-insensitive substring over id/label/actor/detail.',
        },
        'since': <String, dynamic>{
          'type': 'string',
          'description': 'ISO-8601 lower bound on a record clock.',
        },
        'limit': <String, dynamic>{
          'type': 'integer',
          'minimum': 1,
          'maximum': 512,
        },
        'cursor': <String, dynamic>{
          'type': 'string',
          'description': 'The nextCursor returned by a previous page.',
        },
      },
    }),
  ),
);

bool _armed(final Object? raw) {
  if (raw == true) return true;
  if (raw is Map) {
    final value = raw['armed'];
    return value == true || value == 'true';
  }
  return false;
}

AgentCallEntry _act() => mcpToolkitTool(
  handler: (final parameters) {
    final verb = (parameters['verb'] ?? '').trim();
    if (verb.isEmpty) {
      return MCPCallResult(
        message: 'world_act refused: missing_parameters (verb)',
        parameters: _fail('missing_parameters', 'verb is required'),
      );
    }
    final id = parameters['id'];
    final Object? dryRunArg = parameters['dryRun'];
    final dryRun = dryRunArg == true || dryRunArg == 'true';
    if (dryRun) {
      return MCPCallResult(
        message: 'world_act dry run — no write was attempted.',
        parameters: <String, Object?>{
          'ok': true,
          'dryRun': true,
          'verb': verb,
          'id': ?id,
        },
      );
    }

    final world = WorldStateService.debugInstances.isEmpty
        ? null
        : WorldStateService.debugInstances.last;
    final config = world?.readConfigDocument() ?? const <String, Object?>{};
    if (!_armed(config[worldActConfigKey])) {
      return MCPCallResult(
        message: 'world_act refused: world_act_not_armed',
        parameters: <String, Object?>{
          ..._fail(
            'world_act_not_armed',
            'harness config must explicitly set "$worldActConfigKey": '
            'true (or {armed: true}) before any write attempt',
          ),
          'verb': verb,
          'id': ?id,
        },
      );
    }

    // No new write authority is introduced by this surface: the armed
    // key only permits an ATTEMPT, and the executor is not registered
    // here. The named refusal is the honest answer until a harness-owned
    // verb binding exists.
    return MCPCallResult(
      message: 'world_act refused: world_act_unbound',
      parameters: <String, Object?>{
        ..._fail(
          'world_act_unbound',
          'no harness-owned executor is bound to world_act; '
          'this app adds no write authority',
        ),
        'verb': verb,
        'id': ?id,
      },
    );
  },
  definition: MCPToolDefinition(
    name: 'world_act',
    description:
        'Write-shape placeholder for the observation surface. Denied by '
        'default (world_act_not_armed) unless the harness-owned config '
        'explicitly arms "$worldActConfigKey"; even armed it binds no '
        'executor and adds no write authority. dryRun echoes verb/id. '
        'Debug/profile only.',
    inputSchema: ObjectSchema.fromMap(<String, dynamic>{
      'type': 'object',
      'properties': <String, dynamic>{
        'verb': <String, dynamic>{'type': 'string'},
        'id': <String, dynamic>{'type': 'string'},
        'dryRun': <String, dynamic>{'type': 'boolean'},
      },
      'required': <String>['verb'],
    }),
  ),
);
