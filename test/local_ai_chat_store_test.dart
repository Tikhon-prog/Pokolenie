import 'package:flutter_test/flutter_test.dart';
import 'package:navigator/local_ai_chat_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('saves, loads and deletes a chat', () async {
    final chat = AiChat.empty()..lines.add(AiChatLine(true, 'Какие у меня допы'));
    await AiChatStore.save(chat);

    final saved = await AiChatStore.load();
    expect(saved.single.title, 'Какие у меня допы');

    await AiChatStore.delete(chat.id);
    expect(await AiChatStore.load(), isEmpty);
  });

  test('does not save a chat without a user question', () async {
    await AiChatStore.save(AiChat.empty()..lines.add(AiChatLine(false, 'Привет')));
    expect(await AiChatStore.load(), isEmpty);
  });
}
