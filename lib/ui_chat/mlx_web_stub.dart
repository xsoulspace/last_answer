// Web stub for MLX native types (unavailable on web).
class MlxNativeTextClient {
  static MlxNativeTextClient lazyQwen() =>
      throw UnsupportedError('MLX native unavailable on web');
  static MlxNativeTextClient lazyLfm2() =>
      throw UnsupportedError('MLX native unavailable on web');
}

class MlxModelCatalogEntry {
  const MlxModelCatalogEntry();
}

class MlxModelRuntime {
  const MlxModelRuntime();
}

class MlxModelInstaller {
  const MlxModelInstaller();
}

class MlxLoadGate {
  static final defaults = MlxLoadGate(minFreeMegabytes: 0);
  final int minFreeMegabytes;
  const MlxLoadGate({required this.minFreeMegabytes});
}
