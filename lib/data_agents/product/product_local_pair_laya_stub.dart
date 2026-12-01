// Web stub for laya inference types.
class LayaServeRuntime {
  LayaServeRuntime({required Uri? healthEndpoint, bool spawnOnMiss = false, Duration? healthTimeout, dynamic processStarter});
  Uri? get healthEndpoint => null;
}

dynamic layaDecisionBinding({dynamic runtime, String? apiKey, String model = 'laya', Uri? endpoint, int maxCalls = 96, int? maxSharedCalls, Duration? deadline, dynamic onDecision, dynamic onStop, dynamic onActorDecision, dynamic diagnostics, dynamic onDiagnosticEvent, dynamic httpClientOverride}) =>
    throw UnsupportedError('Laya unavailable on web');
