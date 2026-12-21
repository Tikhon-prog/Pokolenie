import 'dart:convert';
import 'dart:io' show ZLibDecoder;
import 'dart:typed_data';

/// Текстовый файл, прикреплённый к вопросу помощнику.
class AiAttachment {
  const AiAttachment(this.name, this.text);
  final String name;
  final String text;

  static const maxBytes = 2 * 1024 * 1024;

  /// Читает текст из файла. Ошибка [FormatException] содержит причину для
  /// пользователя. Модель не видит картинки, поэтому их прочитать нельзя.
  factory AiAttachment.decode(String name, Uint8List bytes) {
    if (bytes.length > maxBytes) {
      throw const FormatException('Файл больше 2 МБ. Выбери файл меньше.');
    }
    final lower = name.toLowerCase();
    final String text;
    if (lower.endsWith('.docx')) {
      text = _docxText(bytes);
    } else if (bytes.length >= 2 && bytes[0] == 0xFF && bytes[1] == 0xFE) {
      text = String.fromCharCodes([
        for (var i = 2; i + 1 < bytes.length; i += 2) bytes[i] | (bytes[i + 1] << 8),
      ]);
    } else if (bytes.contains(0)) {
      throw const FormatException(
          'Помощник читает только текст: txt, md, csv, json и docx. Картинки и PDF он не читает.');
    } else {
      text = _plainText(bytes);
    }
    final clean = text.replaceAll('\r', '').trim();
    if (clean.isEmpty) throw const FormatException('В файле нет текста.');
    return AiAttachment(name, clean);
  }

  static String _plainText(Uint8List bytes) {
    try {
      final text = utf8.decode(bytes);
      return text.startsWith('\uFEFF') ? text.substring(1) : text;
    } on FormatException {
      // Старые русские файлы часто записаны в Windows-1251.
      const special = {
        0x85: 0x2026, 0x96: 0x2013, 0x97: 0x2014,
        0xA8: 0x0401, 0xB8: 0x0451, 0xB9: 0x2116,
      };
      return String.fromCharCodes([
        for (final byte in bytes)
          byte >= 0xC0 ? 0x0410 + byte - 0xC0 : special[byte] ?? byte,
      ]);
    }
  }

  static String _docxText(Uint8List bytes) {
    const damaged = FormatException('Не удалось прочитать файл Word.');
    try {
      final xml = _zipEntry(bytes, 'word/document.xml');
      if (xml == null) throw damaged;
      return utf8
          .decode(xml)
          .replaceAll('</w:p>', '\n')
          .replaceAll('<w:tab/>', '\t')
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&apos;', "'")
          .replaceAll('&amp;', '&');
    } catch (_) {
      throw damaged;
    }
  }

  /// Минимальное чтение одного файла из zip-архива.
  static Uint8List? _zipEntry(Uint8List bytes, String wanted) {
    final data = ByteData.sublistView(bytes);
    int u16(int at) => data.getUint16(at, Endian.little);
    int u32(int at) => data.getUint32(at, Endian.little);
    for (var end = bytes.length - 22; end >= 0 && end >= bytes.length - 65557; end--) {
      if (u32(end) != 0x06054b50) continue;
      var at = u32(end + 16);
      for (var n = u16(end + 10); n > 0; n--) {
        if (u32(at) != 0x02014b50) return null;
        final nameLength = u16(at + 28);
        final name = utf8.decode(bytes.sublist(at + 46, at + 46 + nameLength),
            allowMalformed: true);
        if (name == wanted) {
          if (u32(at + 24) > 20 * 1024 * 1024) return null;
          final local = u32(at + 42);
          final start = local + 30 + u16(local + 26) + u16(local + 28);
          final packed = bytes.sublist(start, start + u32(at + 20));
          final method = u16(at + 10);
          if (method == 0) return packed;
          if (method != 8) return null;
          return Uint8List.fromList(ZLibDecoder(raw: true).convert(packed));
        }
        at += 46 + nameLength + u16(at + 30) + u16(at + 32);
      }
      return null;
    }
    return null;
  }
}
