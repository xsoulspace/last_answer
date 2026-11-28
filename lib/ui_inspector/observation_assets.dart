/// The platform-neutral shape of the device-local asset facts folded into
/// the observation's `assets` section. The IO implementation lives beside
/// this file; web gets the honest stub. Every field here comes from a real
/// file (path, size, modified clock) — nothing is synthesized.
library;

final class AssetFact {
  const AssetFact({
    required this.id,
    required this.label,
    required this.detail,
    this.at,
    this.data = const <String, Object?>{},
  });

  final String id;
  final String label;
  final String? detail;
  final DateTime? at;
  final Map<String, Object?> data;
}

final class LocalAssetFacts {
  const LocalAssetFacts(this.facts, this.absences);

  final List<AssetFact> facts;
  final List<String> absences;
}
