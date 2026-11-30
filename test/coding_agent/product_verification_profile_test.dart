import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lastanswer/data_agents/product/product_workspace_tooling.dart';

void main() {
  test(
    'existing profile preserves dependency-free verifier composition',
    () async {
      final tooling = ProductWorkspaceTooling.forProfile('existing');
      expect(tooling.useProductCompiler, false);
      expect(tooling.verificationScratchPaths, ['.dart_tool']);
      expect(tooling.standingAuthority, isNull);
      expect(tooling.verificationDescription, contains('dependency-free'));
      // The profile injects NO compiler: `prepare` installs the
      // dependency-free verifier that refuses to execute a candidate.
      // Prove that fallback through a hermetic support directory rather
      // than expecting a callback on the tooling object itself.
      expect(tooling.verifyCandidate, isNull);
      final root = Directory.systemTemp.createTempSync('la_verify_profile_');
      addTearDown(() => root.deleteSync(recursive: true));
      File('${root.path}/main.dart').writeAsStringSync('void main() {}\n');
      final hermetic = ProductWorkspaceTooling(
        verificationDescription: tooling.verificationDescription,
        verificationScratchPaths: tooling.verificationScratchPaths,
        useProductCompiler: tooling.useProductCompiler,
        standingAuthority: tooling.standingAuthority,
        supportDirectory: () async => root,
      );
      final binding = await hermetic.prepare(root.path);
      final check = await binding.verifyCandidate(root);
      expect(check.ok, isFalse);
      expect(
        check.evidence,
        containsPair('error', 'coding_contained_verifier_unavailable'),
      );
      expect(check.evidence, containsPair('candidateExecuted', false));
    },
  );

  test('package_snapshot is the explicit retained compiler composition', () {
    final tooling = ProductWorkspaceTooling.forProfile('package_snapshot');
    expect(tooling.useProductCompiler, true);
    expect(tooling.verifyCandidate, isNull);
    expect(tooling.verificationScratchPaths, ['.dart_tool']);
    expect(tooling.standingAuthority, isNull);
    expect(
      tooling.verificationDescription,
      contains('Opt-in captured package'),
    );
  });

  test('unknown profile refuses by name without fallback', () {
    expect(
      () => ProductWorkspaceTooling.forProfile('unknown'),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'unknown_verification_profile',
        ),
      ),
    );
  });

  test('ordinary product singleton follows the explicit build profile', () {
    // Exercise the actual public build selection, including the default.
    // ignore: do_not_use_environment
    const selected = String.fromEnvironment(
      'LAST_ANSWER_CODING_VERIFICATION_PROFILE',
      defaultValue: 'existing',
    );
    expect(
      ProductWorkspaceTooling.instance.useProductCompiler,
      selected == 'package_snapshot',
    );
    expect(ProductWorkspaceTooling.instance.standingAuthority, isNull);
  });
}
