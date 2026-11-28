// Web (and any non-`dart:io` target) has no local asset plane. The
// caller's `assets` section names this absence; no fake rows are emitted.
import 'package:lastanswer/ui_inspector/observation_assets.dart';

Future<LocalAssetFacts> gatherLocalAssetFacts() async => const LocalAssetFacts(
  <AssetFact>[],
  <String>['local note/generated-image files are unavailable on this platform'],
);
