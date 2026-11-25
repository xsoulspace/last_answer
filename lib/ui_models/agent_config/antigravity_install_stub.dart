/// Web build of the Antigravity install action. The desktop file is
/// selected with a conditional import. The settings pane hides the
/// buttons when [kIsWeb] is true, so these bodies do not run.
Future<({String command, List<String> args})> installManagedAntigravity() =>
    Future<({String command, List<String> args})>.error(
      UnsupportedError('Antigravity install is desktop only'),
    );

Future<bool> signInManagedAntigravity({
  required String command,
  required List<String> args,
}) => Future<bool>.error(
  UnsupportedError('Antigravity sign-in is desktop only'),
);
