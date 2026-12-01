// Web stub for agentic host laya types.
enum LayaLaneMode { lazyShared, attachOnly }

class LayaLaneConfig {
  const LayaLaneConfig({required this.mode, required this.baseUrl});
  final LayaLaneMode mode;
  final Uri baseUrl;
  Uri get healthEndpoint => baseUrl.replace(path: '/health');
  Uri get decisionEndpoint => baseUrl.replace(path: '/v1/systemone');
  int get servePort => baseUrl.port == 0 ? 8000 : baseUrl.port;
}

LayaLaneConfig resolveLayaLaneConfig(Map<String, String> environment) =>
    LayaLaneConfig(mode: LayaLaneMode.attachOnly, baseUrl: Uri.parse('http://127.0.0.1:8000'));

dynamic inProcessLayaServeStarter({required Uri healthEndpoint}) =>
    throw UnsupportedError('Laya serve unavailable on web');
