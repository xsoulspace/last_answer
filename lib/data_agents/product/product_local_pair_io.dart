import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:lastanswer/data_agents/product/product_cloud_resource.dart';
import 'package:lastanswer/data_journal/palette_lanes.dart';
import 'package:xsoulspace_agentic_host/xsoulspace_agentic_host.dart';
import 'package:xsoulspace_inference_core/xsoulspace_inference_core.dart';
import 'package:xsoulspace_inference_laya/xsoulspace_inference_laya.dart';
import 'package:xsoulspace_inference_openrouter/xsoulspace_inference_openrouter.dart';

/// Device-owned, opt-in resource composition. Existing subscription consent,
/// native source authority and the ordinary task pump remain the owners.
final class ProductLocalPair {
  ProductLocalPair({
    required this.snapshotDir,
    this.maxLocalCalls = 6,
    this.resource = 'qwen',
    this.routeWithLaya = true,
    this.model,
  }) {
    qwen = qwenTextBinding(
      snapshotDir: snapshotDir,
      onEvent: (event) => events.add({
        'at': DateTime.now().toUtc().toIso8601String(),
        ...event,
      }),
      generationOptions: const GenerationOptions(
        maxTokens: 1536,
        thinking: false,
      ),
    );
    final lane = resolveLayaLaneConfig(Platform.environment);
    runtime = LayaServeRuntime(
      healthEndpoint: lane.healthEndpoint,
      spawnOnMiss: lane.mode == LayaLaneMode.lazyShared,
      healthTimeout: const Duration(minutes: 2),
      processStarter: inProcessLayaServeStarter(
        healthEndpoint: lane.healthEndpoint,
      ),
    );
    laya = layaDecisionBinding(
      runtime: runtime,
      endpoint: lane.decisionEndpoint,
      maxSharedCalls: 48,
    );
  }

  /// Per-doc registry of the configured opt-in routing pair. Was
  /// ProductAutonomy.localPairs; the autonomy loop retired with ADR 0023's
  /// materialization lane (2026-11-21) and the pair feature stayed.
  static final pairs = <String, ProductLocalPair>{};
  static final cloudBudget = ProductCloudBudget(
    File(
      '${Platform.environment['HOME']}/Library/Application Support/dev.xsoulspace.lastAnswer/product_cloud_comparison_budget.json',
    ),
  );
  /// The harness palette's declared primary generative cast, as a
  /// provider-side model id — the same config chain `WorldStateService`
  /// reads (the global `~/.xsoulspace/config.json`, no checkout walk-up).
  /// Only an OpenRouter primary can ride this hosted lane; a builtin or a
  /// different transport is an honest absence, not a guessed wire id.
  /// Passing [palette] makes the resolution hermetic for tests.
  static String? harnessPrimaryModel([PaletteConfig? palette]) {
    final config = palette ?? loadPaletteConfig();
    if (config == null) return null;
    final entry = config.primaryGenerative;
    if (entry == null || entry.builtin || entry.model == null) return null;
    final provider = entry.provider == null
        ? null
        : config.provider(entry.provider!);
    if (provider == null || provider.transport.wireName != 'openrouter') {
      return null;
    }
    // `model_id` is the harness's optional wire alias; the cast's own id
    // stays the unambiguous default.
    return provider.model(entry.model!)?.modelId ?? entry.model;
  }

  /// Provider reachability check. A `:free` cast still needs a non-empty
  /// key and a 200 auth/key response, but it is NOT gated by a remaining-USD
  /// balance (which is exhausted) or by an unknown prior paid bill. The
  /// provider's remaining balance is reported verbatim, never spent.
  static Future<Map<String, Object?>> preflightCloud({
    String? model,
    http.Client? httpClient,
    Map<String, String>? environment,
  }) async {
    final key = (environment ?? Platform.environment)['OPENROUTER_API_KEY'];
    if (key == null || key.isEmpty) {
      return {'ok': false, 'error': 'openrouter_key_unavailable'};
    }
    final chatModel =
        model ?? harnessPrimaryModel() ?? ProductCloudClient.fallbackModel;
    final free = isFreeModelId(chatModel);
    final client = httpClient ?? http.Client();
    try {
      final response = await client
          .get(
            Uri.parse('https://openrouter.ai/api/v1/auth/key'),
            headers: {'Authorization': 'Bearer $key'},
          )
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map || decoded['data'] is! Map) {
        return {'ok': false, 'error': 'cloud_budget_preflight_failed'};
      }
      final data = decoded['data'] as Map;
      final remaining = data['limit_remaining'];
      if (response.statusCode != 200) {
        return {'ok': false, 'error': 'cloud_budget_preflight_failed'};
      }
      if (!free) {
        if (remaining is! num || remaining <= 0 || cloudBudget.unknown) {
          return {'ok': false, 'error': 'cloud_budget_preflight_failed'};
        }
        if (remaining < cloudBudget.limit) {
          cloudBudget.limit = remaining.toDouble();
        }
      }
      return {
        'ok': true,
        'model': chatModel,
        'free': free,
        if (remaining is num) 'providerRemainingUsd': remaining,
        'trial': cloudBudget.summary,
      };
    } on Object {
      return {'ok': false, 'error': 'cloud_budget_preflight_unavailable'};
    } finally {
      if (httpClient == null) client.close();
    }
  }

  final String resource;
  final bool routeWithLaya;

  /// An explicit model override, when an operator does not want the
  /// palette's declared primary cast for this document.
  final String? model;

  /// The hosted lane's provider-side model id: explicit override, else the
  /// harness palette's declared primary generative cast, else the paid
  /// fallback when no cast is declared.
  late final String cloudModel =
      model ?? harnessPrimaryModel() ?? ProductCloudClient.fallbackModel;

  /// The two resources that ride the hosted cloud lane (`deepseek` stays
  /// the backward-compatible name; `harness` follows the declared cast).
  bool get usesCloud => resource == 'deepseek' || resource == 'harness';

  late final cloud = InferenceClientBinding(
    modelName: OpenRouterModelNames.openRouter,
    defaultModel: cloudModel,
    generationOptions: const GenerationOptions(maxTokens: 4096, temperature: 0),
    createClient: (_) => ProductCloudClient(
      apiKey: Platform.environment['OPENROUTER_API_KEY'] ?? '',
      budget: cloudBudget,
      model: cloudModel,
    ),
  );
  final String snapshotDir;
  final int maxLocalCalls;
  late final NativeTextClientBinding qwen;
  late final JevClientBinding laya;
  late final LayaServeRuntime runtime;
  final events = <Map<String, Object?>>[];
  final _bindings = Expando<HarnessBackendBinding>();

  HarnessBackendBinding forEscalation(HarnessBackendBinding escalation) =>
      _bindings[escalation] ??= resource == 'luna'
      ? escalation
      : !routeWithLaya
      ? (usesCloud ? cloud.binding : qwen.binding)
      : DecisionRoutedGenerationBinding(
          local: usesCloud ? cloud.binding : qwen.binding,
          escalation: escalation,
          decide: laya.decideOnce,
          cancelDecision: laya.provider.cancel,
          maxLocalCalls: maxLocalCalls,
          escalateOnAbstention: true,
          onEvent: (event) => events.add({
            'at': DateTime.now().toUtc().toIso8601String(),
            ...event,
          }),
        ).binding;

  Map<String, Object?> toJson() => {
    'resource': resource,
    'routeWithLaya': routeWithLaya,
    if (usesCloud) 'model': cloudModel,
    if (usesCloud) 'free': isFreeModelId(cloudModel),
    if (usesCloud) 'cloudBudget': cloudBudget.summary,
    if (usesCloud) 'cloudBilling': cloudBudget.events,
    'qwenSnapshot': snapshotDir,
    'localQuarantined': qwen.isQuarantined,
    'thinking': false,
    'outputTokens': resource == 'qwen'
        ? 1536
        : usesCloud
        ? 4096
        : null,
    'inferenceDeadlineMs': 30000,
    'loadDeadlineMs': 120000,
    'settlementDeadlineMs': 5000,
    'maxLocalCallsPerActor': maxLocalCalls,
    'selectorCalls': laya.providerCalls,
    'selectorReadiness': laya.provider.readiness.reasonCode,
    'layaRuntime': {
      'state': runtime.status.$1.name,
      'detail': runtime.status.$2,
    },
    'localFailureCeiling': 2,
    'abstentionPolicy': 'explicitly_authorized_luna_escalation',
    'events': events,
  };
}
