// The native asset plane: note images under `<documents>/note-assets/`
// (the root NoteAssetStore owns, LA ADR 0029) and generated images under
// `<support>/generated-images` (the dir ImageGenerationService
// materializes into). Files are read only — no bytes enter the
// observation, and a missing/unreadable plane becomes a NAMED absence.
import 'dart:io';

import 'package:lastanswer/data_journal/note_asset_store.dart'
    show NoteAssetStore;
import 'package:path_provider/path_provider.dart';
import 'package:xsoulspace_agentic_harness/xsoulspace_agentic_harness.dart'
    show assetMimeFromPath;

import 'package:lastanswer/ui_inspector/observation_assets.dart';

Future<LocalAssetFacts> gatherLocalAssetFacts() async {
  final facts = <AssetFact>[];
  final absences = <String>[];

  List<AssetFact> scan({
    required final String plane,
    required final String rootPath,
    required final String documentsRoot,
  }) {
    final rows = <AssetFact>[];
    final root = Directory(rootPath);
    if (!root.existsSync()) return rows;
    for (final entity in root.listSync(recursive: true)) {
      if (entity is! File) continue;
      final stat = entity.statSync();
      final relative = entity.path
          .replaceAll('\\', '/')
          .replaceFirst(documentsRoot.replaceAll(r'\', '/'), '')
          .replaceFirst(RegExp(r'^/'), '');
      rows.add(
        AssetFact(
          id: 'asset:$plane:$relative',
          label: relative,
          detail: '${stat.size} bytes',
          at: stat.modified,
          data: <String, Object?>{
            'plane': plane,
            'path': relative,
            'mimeFromName': assetMimeFromPath(relative),
            'bytes': stat.size,
            'modified': stat.modified.toUtc().toIso8601String(),
          },
        ),
      );
    }
    return rows;
  }

  try {
    final documents = await getApplicationDocumentsDirectory();
    facts.addAll(
      scan(
        plane: 'note',
        rootPath: '${documents.path}/${NoteAssetStore.relativeRoot}',
        documentsRoot: documents.path,
      ),
    );
  } on Object catch (error) {
    absences.add('note asset files unreadable: $error');
  }

  try {
    final support = await getApplicationSupportDirectory();
    facts.addAll(
      scan(
        plane: 'generated',
        rootPath: '${support.path}/generated-images',
        documentsRoot: support.path,
      ),
    );
  } on Object catch (error) {
    absences.add('generated image files unreadable: $error');
  }

  return LocalAssetFacts(facts, absences);
}
