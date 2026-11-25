/// Download or archive problem. A hash miss is [AntigravityHashMismatch].
class AntigravityInstallException implements Exception {
  AntigravityInstallException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AntigravityHashMismatch extends AntigravityInstallException {
  AntigravityHashMismatch({required this.expected, required this.actual})
    : super('hash mismatch');

  final String expected;
  final String actual;
}
