import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/common_imports.dart';
import 'package:lastanswer/ui_documents/legacy_project_migration.dart';
import 'package:lastanswer/ui_settings/features/features.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    // Call once: repeated mocks desync SharedPreferences' cached instance.
    SharedPreferences.setMockInitialValues({});
  });

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('last_answer_storage');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
    StorageBackendsNotifier.payloadBuilder = null;
    StorageBackendsNotifier.restoreApplier = null;
    StorageBackendsNotifier.fullBackupAssetCollector = null;
    StorageBackendsNotifier.fullBackupAssetRestorer = null;
    StorageBackendsNotifier.fullBackupSettingsCollector = null;
    StorageBackendsNotifier.fullBackupSettingsApplier = null;
  });

  final payloadV1 = jsonEncode({
    'projects': [
      {'id': 'p1', 'title': 'First idea'},
    ],
    'tags': <String>[],
  });
  final payloadV2 = jsonEncode({
    'projects': [
      {'id': 'p1', 'title': 'First idea'},
      {'id': 'p2', 'title': 'Second idea'},
    ],
    'tags': ['tagged'],
  });

  group('filesystem backend', () {
    test('replicate then restore round-trips the payload', () async {
      final notifier = StorageBackendsNotifier.instance;
      await notifier.setFilesystemPath(tempDir.path);

      final report = await notifier.replicate(
        backend: StorageBackendId.filesystem,
        jsonPayload: payloadV1,
      );
      expect(report.ok, isTrue, reason: report.message);
      expect(report.bytes, payloadV1.length);

      // The file actually landed in the chosen folder.
      final file = File('${tempDir.path}/last-answer-data.json');
      expect(file.existsSync(), isTrue);
      expect(await file.readAsString(), payloadV1);

      final restored = await notifier.restore(StorageBackendId.filesystem);
      expect(restored.ok, isTrue, reason: restored.message);
      expect(notifier.lastPayload, payloadV1);
    });

    test('re-replication syncs newer payloads (v2 wins)', () async {
      final notifier = StorageBackendsNotifier.instance;
      await notifier.setFilesystemPath(tempDir.path);

      await notifier.replicate(
        backend: StorageBackendId.filesystem,
        jsonPayload: payloadV1,
      );
      await notifier.replicate(
        backend: StorageBackendId.filesystem,
        jsonPayload: payloadV2,
      );

      final restored = await notifier.restore(StorageBackendId.filesystem);
      expect(restored.ok, isTrue);
      expect(notifier.lastPayload, payloadV2);
    });
  });

  group('git offline backend', () {
    test('replicate then restore round-trips the payload', () async {
      final notifier = StorageBackendsNotifier.instance;
      final gitDir = Directory('${tempDir.path}/repo')..createSync();
      await notifier.setGitPath(gitDir.path);

      final report = await notifier.replicate(
        backend: StorageBackendId.gitOffline,
        jsonPayload: payloadV1,
      );
      expect(report.ok, isTrue, reason: report.message);

      final restored = await notifier.restore(StorageBackendId.gitOffline);
      expect(restored.ok, isTrue, reason: restored.message);
      expect(notifier.lastPayload, payloadV1);
    }, timeout: const Timeout(Duration(minutes: 2)));

    test('re-replication commits and syncs newer payloads', () async {
      final notifier = StorageBackendsNotifier.instance;
      final gitDir = Directory('${tempDir.path}/repo')..createSync();
      await notifier.setGitPath(gitDir.path);

      await notifier.replicate(
        backend: StorageBackendId.gitOffline,
        jsonPayload: payloadV1,
      );
      await notifier.replicate(
        backend: StorageBackendId.gitOffline,
        jsonPayload: payloadV2,
      );

      final restored = await notifier.restore(StorageBackendId.gitOffline);
      expect(restored.ok, isTrue);
      expect(notifier.lastPayload, payloadV2);

      // A versioned repository was really created on disk.
      expect(Directory('${gitDir.path}/.git').existsSync(), isTrue);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('backend selection persistence', () {
    test('selection survives reload from SharedPreferences', () async {
      final notifier = StorageBackendsNotifier.instance;
      await notifier.selectBackend(StorageBackendId.filesystem);
      await notifier.setFilesystemPath('/tmp/last-answer-fs');

      final reloaded = StorageBackendsNotifier.instance;
      await reloaded.load();

      expect(reloaded.active, StorageBackendId.filesystem);
      expect(reloaded.filesystemPath, '/tmp/last-answer-fs');
      expect(reloaded.isConfigured, isTrue);
    });

    test('unknown persisted name falls back to localDb', () async {
      // Clear the new v2 key so migration from v1 is exercised.
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('storage_backend_config_v2');
      await prefs.setString(
        'storage_backend_config_v1',
        jsonEncode({'backend': 'nope'}),
      );
      final notifier = StorageBackendsNotifier.instance;
      await notifier.load();
      expect(notifier.active, StorageBackendId.localDb);
    });
  });

  group('payload hooks (used by MCP tools without UI)', () {
    test('backupNow uses payloadBuilder and restoreNow applies', () async {
      final notifier = StorageBackendsNotifier.instance;
      // These tests are about payload hooks, not git. Pin the filesystem
      // backend explicitly: the singleton keeps the previous selection, and
      // an inherited gitOffline made this test race with its own branch init.
      await notifier.setFilesystemPath(tempDir.path);
      await notifier.selectBackend(StorageBackendId.filesystem);

      String? applied;
      StorageBackendsNotifier.payloadBuilder = () async => payloadV1;
      StorageBackendsNotifier.restoreApplier = (final json) async {
        applied = json;
      };

      final backup = await notifier.backupNow();
      expect(backup.ok, isTrue, reason: backup.message);

      var restored = await notifier.restoreNow();
      expect(restored.ok, isTrue, reason: restored.message);
      expect(applied, payloadV1);

      // Read-only restore does not touch the live DB.
      applied = null;
      restored = await notifier.restoreNow(apply: false);
      expect(restored.ok, isTrue);
      expect(applied, isNull);
    }, timeout: const Timeout(Duration(minutes: 2)));
  });

  group('full-device JSON payload', () {
    test('encode/decode round-trips rows, asset bytes and settings', () {
      final assets = [
        const FullBackupAsset(
          path: 'note-assets/note-1/a.png',
          bytes: [0x89, 0x50, 0x4e, 0x47],
        ),
        const FullBackupAsset(
          path: 'note-assets/note-2/b.png',
          bytes: [1, 2, 3],
        ),
      ];
      const settings = {'locale': 'it', 'user': '{"themeMode":"dark"}'};
      final payload = FullDevicePayload.encode(
        dbSaveJson: jsonDecode(payloadV2) as Map<String, dynamic>,
        assets: assets,
        settings: settings,
      );
      final raw = jsonDecode(payload) as Map<String, dynamic>;
      expect(FullDevicePayload.isFull(raw), isTrue);
      // An older app still reads the legacy top-level keys from the same
      // bytes — the envelope only adds keys.
      expect(
        raw['projects'],
        (jsonDecode(payloadV2) as Map<String, dynamic>)['projects'],
      );

      final decoded = FullDevicePayload.decode(payload);
      expect(jsonEncode(decoded.dbSaveJson), payloadV2);
      expect(
        decoded.assets.map((final a) => a.path).toList(),
        assets.map((final a) => a.path).toList(),
      );
      for (var i = 0; i < assets.length; i++) {
        expect(decoded.assets[i].bytes, assets[i].bytes);
      }
      expect(decoded.settings, settings);
    });

    test('backup + restore applies rows, assets and settings via hooks',
        () async {
      final notifier = StorageBackendsNotifier.instance;
      await notifier.setFilesystemPath(tempDir.path);
      await notifier.selectBackend(StorageBackendId.filesystem);
      const assets = [
        FullBackupAsset(path: 'note-assets/note-1/a.png', bytes: [10, 20, 30]),
      ];
      const settings = <String, dynamic>{'locale': 'it', 'user': '{"x":1}'};
      List<FullBackupAsset>? restoredAssets;
      Map<String, dynamic>? restoredSettings;
      String? applied;
      StorageBackendsNotifier.payloadBuilder = () async => payloadV2;
      StorageBackendsNotifier.fullBackupAssetCollector = (final _) async =>
          assets;
      StorageBackendsNotifier.fullBackupSettingsCollector = () async => settings;
      StorageBackendsNotifier.restoreApplier = (final json) async {
        applied = json;
      };
      StorageBackendsNotifier.fullBackupAssetRestorer = (final a) async {
        restoredAssets = a;
      };
      StorageBackendsNotifier.fullBackupSettingsApplier = (final s) async {
        restoredSettings = s;
      };

      final backup = await notifier.backupNow();
      expect(backup.ok, isTrue, reason: backup.message);
      final raw = jsonDecode(
            await File('${tempDir.path}/last-answer-data.json').readAsString(),
          )
          as Map<String, dynamic>;
      expect(FullDevicePayload.isFull(raw), isTrue);
      expect(raw[FullDevicePayload.assetsKey], hasLength(1));
      expect(raw[FullDevicePayload.settingsKey], settings);

      final restored = await notifier.restoreNow(
        backend: StorageBackendId.filesystem,
      );
      expect(restored.ok, isTrue, reason: restored.message);
      expect(applied, payloadV2);
      expect(restoredAssets, isNotNull);
      expect(restoredAssets!.single.path, assets.single.path);
      expect(restoredAssets!.single.bytes, assets.single.bytes);
      expect(restoredSettings, settings);
    });

    test('a legacy payload still restores rows unchanged', () async {
      final notifier = StorageBackendsNotifier.instance;
      await notifier.setFilesystemPath(tempDir.path);
      await notifier.replicate(
        backend: StorageBackendId.filesystem,
        jsonPayload: payloadV1,
      );
      String? applied;
      var extrasApplied = 0;
      StorageBackendsNotifier.restoreApplier = (final json) async {
        applied = json;
      };
      StorageBackendsNotifier.fullBackupAssetRestorer = (final a) async {
        extrasApplied++;
      };
      StorageBackendsNotifier.fullBackupSettingsApplier = (final s) async {
        extrasApplied++;
      };

      final restored = await notifier.restoreNow(
        backend: StorageBackendId.filesystem,
      );
      expect(restored.ok, isTrue, reason: restored.message);
      expect(applied, payloadV1);
      expect(extrasApplied, 0);
    });
  });

  group('legacy fixture migration', () {
    test('a checked-in old backup fixture migrates without losing data', () {
      final fixture = File(
        '${Directory.current.path}/test/fixtures/legacy_projects_v0.json',
      ).readAsStringSync();
      final dbSave = DbSaveModel.fromJson(
        jsonDecode(fixture) as Map<String, dynamic>,
      );
      expect(dbSave.projects, hasLength(2));

      String localize(final LocalizedTextModel text) =>
          text.en.isNotEmpty ? text.en : text.ru;
      final docs = LegacyProjectMigration.convertAll(
        dbSave.projects,
        localizeQuestion: localize,
      );
      expect(docs, hasLength(2));

      final note = dbSave.projects.first as ProjectModelNote;
      final noteDoc = docs.first;
      expect(noteDoc.id.value, 'legacy-note-${note.id.value}');
      expect(noteDoc.createdAt, note.createdAt);
      expect(
        noteDoc.tagsIds.map((final t) => t.value).toList(),
        note.tagsIds.map((final t) => t.value).toList(),
      );
      expect(noteDoc.blocks.map((final b) => b.content).join('\n\n'), note.note);
      expect(
        noteDoc.blocks.every((final b) => b.type == DocBlockType.paragraph),
        isTrue,
      );

      final idea = dbSave.projects.last as ProjectModelIdea;
      final ideaDoc = docs.last;
      expect(ideaDoc.id.value, 'legacy-idea-${idea.id.value}');
      expect(ideaDoc.title, idea.title);
      expect(ideaDoc.createdAt, idea.createdAt);
      expect(
        ideaDoc.tagsIds.map((final t) => t.value).toList(),
        idea.tagsIds.map((final t) => t.value).toList(),
      );
      final contents = ideaDoc.blocks.map((final b) => b.content).toList();
      expect(contents.first, idea.title);
      for (final answer in idea.answers) {
        expect(contents, contains(localize(answer.question.title)));
        expect(contents, contains(answer.text));
      }

      // Non-destructive and deterministic: the original rows survive and
      // a second pass produces the same converted ids.
      expect(dbSave.projects.first, isA<ProjectModelNote>());
      expect(dbSave.projects.last, isA<ProjectModelIdea>());
      final again = LegacyProjectMigration.convertAll(
        dbSave.projects,
        localizeQuestion: localize,
      );
      expect(
        again.map((final d) => d.id.value).toList(),
        docs.map((final d) => d.id.value).toList(),
      );
    });
  });
}
