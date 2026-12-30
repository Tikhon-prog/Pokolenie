import 'package:flutter_test/flutter_test.dart';
import 'package:navigator/local_ai_model_validation.dart';

void main() {
  group('GGUF header validation', () {
    test('accepts the exact GGUF magic bytes', () {
      expect(localAiHasGgufMagic([0x47, 0x47, 0x55, 0x46]), isTrue);
    });

    test('rejects truncated and incorrect headers', () {
      expect(localAiHasGgufMagic([0x47, 0x47, 0x55]), isFalse);
      expect(localAiHasGgufMagic([0x50, 0x4B, 0x03, 0x04]), isFalse);
    });
  });

  group('model verification marker', () {
    const hash = 'abc123';
    final modified = DateTime.utc(2026, 12, 30, 12, 30);
    final marker = localAiVerificationMarker(
      sha256: hash,
      size: 491000000,
      modified: modified,
    );

    test('matches unchanged file metadata', () {
      expect(
        localAiVerificationMarkerMatches(
          expected: marker,
          actual: '  $marker\n',
        ),
        isTrue,
      );
    });

    test('does not match changed size or modification time', () {
      final changedSize = localAiVerificationMarker(
        sha256: hash,
        size: 491000001,
        modified: modified,
      );
      final changedTime = localAiVerificationMarker(
        sha256: hash,
        size: 491000000,
        modified: modified.add(const Duration(seconds: 1)),
      );
      final changedHash = localAiVerificationMarker(
        sha256: 'different-hash',
        size: 491000000,
        modified: modified,
      );
      expect(
        localAiVerificationMarkerMatches(
          expected: marker,
          actual: changedSize,
        ),
        isFalse,
      );
      expect(
        localAiVerificationMarkerMatches(
          expected: marker,
          actual: changedTime,
        ),
        isFalse,
      );
      expect(
        localAiVerificationMarkerMatches(
          expected: marker,
          actual: changedHash,
        ),
        isFalse,
      );
    });
  });
}
