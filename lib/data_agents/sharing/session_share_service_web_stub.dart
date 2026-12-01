// Web stub: OpenTunnel FFI is unavailable on web (dart:ffi). Hosting a
// share session is impossible there; these stubs throw UnsupportedError.
class OpenTunnelClient {
  static OpenTunnelClient create() =>
      throw UnsupportedError('OpenTunnel is not available on web');
  Future<OpenTunnelConnection> connect({
    required String profile,
    required Map<String, String> routes,
  }) =>
      throw UnsupportedError('OpenTunnel is not available on web');
}

class OpenTunnelConnection {
  Map<String, String> get urls => const {};
  void close() {}
}
