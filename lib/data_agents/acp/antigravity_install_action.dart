import 'dart:io';

import 'package:headless_core/headless_core.dart';
import 'package:lastanswer/data_agents/acp/antigravity_registry_install.dart';
import 'package:path_provider/path_provider.dart';

/// Downloads the registry binary into the app support folder.
Future<({String command, List<String> args})>
installManagedAntigravity() async {
  final support = await getApplicationSupportDirectory();
  final installed = await AntigravityRegistryInstaller().install(
    cacheRoot: Directory('${support.path}/acp-agents'),
  );
  return (command: installed.command, args: installed.args);
}

/// Starts the saved binary and answers `oauth-personal` when the agent
/// asks. Returns false when the agent advertises no auth method.
/// The credential stays in the agent's own store.
Future<bool> signInManagedAntigravity({
  required String command,
  required List<String> args,
}) async {
  final runtime = AcpAgentRuntime();
  try {
    await runtime
        .start(AcpRuntimeConfig(command: command, arguments: args))
        .timeout(const Duration(seconds: 90));
    try {
      await runtime
          .newSession(Directory.systemTemp.path)
          .timeout(const Duration(minutes: 3));
      return true;
    } on AcpAuthRequiredException catch (error) {
      final method = preferredAcpAuthMethod(
        error.authMethods.map((method) => method.methodId),
      );
      if (method == null) return false;
      await runtime.authenticate(method).timeout(const Duration(minutes: 3));
      return true;
    }
  } finally {
    await runtime.stop();
  }
}
