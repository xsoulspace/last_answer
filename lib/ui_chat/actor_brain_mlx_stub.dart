// Web stub for MLX native types (unavailable on web).
class MlxNativeTextClient {
  static MlxNativeTextClient lazyQwen() =>
      throw UnsupportedError('MLX native unavailable on web');
  static MlxNativeTextClient lazyLfm2() =>
      throw UnsupportedError('MLX native unavailable on web');
}

class CachedQwen3Snapshot {
  const CachedQwen3Snapshot({
    this.variantId = '',
    this.path = '',
  });
  final String variantId;
  final String path;
}

class NativeLoraAttachment {
  const NativeLoraAttachment({this.path = ''});
  final String path;
}

List<CachedQwen3Snapshot> listCachedQwen3Snapshots() => const [];
String? resolveQwen3SnapshotVariant(String variant, {String? hubRoot}) => null;
String? resolveLfm2SnapshotDir(String? override) => null;
String _qwen3VariantLabel(CachedQwen3Snapshot variant) => variant.variantId;
