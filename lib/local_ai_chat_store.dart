import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Одна строка чата.
class AiChatLine {
  AiChatLine(this.fromUser, this.text);
  final bool fromUser;
  String text;

  Map<String, dynamic> toJson() => {'u': fromUser, 't': text};
}

/// Один сохранённый чат.
class AiChat {
  AiChat({required this.id, required this.updated, required this.lines});

  factory AiChat.empty() {
    final now = DateTime.now();
    return AiChat(id: '${now.microsecondsSinceEpoch}', updated: now, lines: []);
  }

  final String id;
  DateTime updated;
  final List<AiChatLine> lines;

  /// Заголовок — это первый вопрос пользователя.
  String get title {
    for (final line in lines) {
      if (!line.fromUser) continue;
      final text = line.text.replaceAll('\n', ' ').trim();
      return text.length > 40 ? '${text.substring(0, 40)}…' : text;
    }
    return 'Новый чат';
  }
}

/// Хранит чаты на устройстве. Каждый школьный аккаунт видит только свои чаты.
class AiChatStore {
  static const maxChats = 30;
  static const maxLines = 200;

  static String _key(SharedPreferences prefs) {
    var userId = '';
    try {
      final account = jsonDecode(prefs.getString('school_user_v1') ?? '');
      if (account is Map) userId = '${account['id'] ?? ''}'.trim();
    } catch (_) {
      // Пользователь не вошёл в школьный аккаунт.
    }
    return 'pokolenie_ai_chats_v1_${userId.isEmpty ? 'local' : userId}';
  }

  /// Возвращает чаты: сначала новые.
  static Future<List<AiChat>> load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final rows = jsonDecode(prefs.getString(_key(prefs)) ?? '[]') as List;
      final chats = [
        for (final row in rows.whereType<Map>())
          AiChat(
            id: '${row['id']}',
            updated: DateTime.tryParse('${row['updated']}') ?? DateTime(2000),
            lines: [
              for (final line in (row['lines'] as List? ?? const []).whereType<Map>())
                AiChatLine(line['u'] == true, '${line['t'] ?? ''}'),
            ],
          ),
      ];
      chats.sort((a, b) => b.updated.compareTo(a.updated));
      return chats;
    } catch (_) {
      return [];
    }
  }

  static Future<void> _write(List<AiChat> chats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(prefs),
      jsonEncode([
        for (final chat in chats.take(maxChats))
          {
            'id': chat.id,
            'updated': chat.updated.toIso8601String(),
            'lines': [
              for (final line in chat.lines.skip(
                  chat.lines.length > maxLines ? chat.lines.length - maxLines : 0))
                line.toJson(),
            ],
          },
      ]),
    );
  }

  /// Сохраняет чат. Чат без вопросов пользователя не сохраняется.
  static Future<void> save(AiChat chat) async {
    if (!chat.lines.any((line) => line.fromUser)) return;
    chat.updated = DateTime.now();
    final chats = await load()
      ..removeWhere((other) => other.id == chat.id);
    await _write([chat, ...chats]);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(prefs));
  }

  static Future<void> delete(String id) async {
    final chats = await load()
      ..removeWhere((chat) => chat.id == id);
    await _write(chats);
  }
}
