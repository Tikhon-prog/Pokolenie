import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:navigator/local_ai_timing.dart';

void main() {
  test('timing logger reports monotonic stage values without payloads', () {
    final messages = <String>[];
    final previous = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) messages.add(message);
    };
    try {
      final timing = LocalAiTiming('test')
        ..addDuration('model_check', const Duration(milliseconds: 12))
        ..addValue('first_token_ms', 34)
        ..addValue('generated_tokens', 7)
        ..addValue('untrusted', 'private prompt text')
        ..finish()
        ..finish();
      expect(messages, hasLength(1));
      expect(messages.single, matches(RegExp(r'.*run=\d+.*')));
      expect(messages.single, contains('event=test'));
      expect(messages.single, contains('model_check_ms=12'));
      expect(messages.single, contains('first_token_ms=34'));
      expect(messages.single, contains('generated_tokens=7'));
      expect(messages.single, isNot(contains('prompt')));
      expect(messages.single, isNot(contains('private prompt text')));
    } finally {
      debugPrint = previous;
    }
  });
}
