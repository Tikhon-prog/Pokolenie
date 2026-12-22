import 'package:flutter_test/flutter_test.dart';
import 'package:navigator/local_ai_chat_page.dart';

void main() {
  test('detects an x86 CPU without AVX2', () {
    expect(localAiCpuLacksAvx2('flags\t\t: fpu sse4_2 popcnt\n'), isTrue);
    expect(localAiCpuLacksAvx2('flags\t\t: fpu avx avx2 fma\n'), isFalse);
    expect(localAiCpuLacksAvx2('Features\t: fp asimd\n'), isFalse);
  });
}
