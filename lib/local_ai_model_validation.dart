/// Pure validation helpers for the on-device GGUF model file.
bool localAiHasGgufMagic(List<int> header) =>
    header.length == 4 && String.fromCharCodes(header) == 'GGUF';

/// Builds the verification marker from immutable model identity and file
/// metadata. A changed size or mtime forces a fresh SHA-256 calculation.
String localAiVerificationMarker({
  required String sha256,
  required int size,
  required DateTime modified,
}) =>
    '$sha256:$size:${modified.microsecondsSinceEpoch}';

bool localAiVerificationMarkerMatches({
  required String expected,
  required String actual,
}) =>
    actual.trim() == expected;
