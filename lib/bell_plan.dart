/// Один отрезок школьного дня для постоянного уведомления с таймером.
class BellSlot {
  const BellSlot({required this.from, required this.to, required this.title, required this.body});
  final DateTime from;
  final DateTime to;
  final String title;
  final String body;
}

/// Строит отрезки «урок» и «перемена» на ближайшие дни.
List<BellSlot> planBellSlots({
  required List<({int day, String time, String subject, String room})> lessons,
  required DateTime now,
  int days = 8,
  int maxSlots = 200,
}) {
  final range = RegExp(r'(\d{1,2}):(\d{2})\s*[-–—]\s*(\d{1,2}):(\d{2})');
  String clock(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  final slots = <BellSlot>[];

  for (var offset = 0; offset < days; offset++) {
    final date = DateTime(now.year, now.month, now.day + offset);
    DateTime at(String hour, String minute) => DateTime(
        date.year, date.month, date.day, int.parse(hour), int.parse(minute));
    final today = <({DateTime start, DateTime end, String what})>[];
    for (final lesson in lessons) {
      if (lesson.day != date.weekday) continue;
      if (lesson.subject.trim().toLowerCase().startsWith('обед')) continue;
      final match = range.firstMatch(lesson.time);
      if (match == null) continue;
      final start = at(match[1]!, match[2]!);
      final end = at(match[3]!, match[4]!);
      if (!end.isAfter(start)) continue;
      final room = lesson.room.trim().isEmpty ? '' : ', кабинет ${lesson.room.trim()}';
      today.add((start: start, end: end, what: '${lesson.subject.trim()}$room'));
    }
    today.sort((a, b) => a.start.compareTo(b.start));

    DateTime? previousEnd;
    void add(DateTime from, DateTime to, String title, String body) {
      if (!to.isAfter(now) || slots.length >= maxSlots) return;
      slots.add(BellSlot(from: from, to: to, title: '$title · в ${clock(to)}', body: body));
    }

    for (var i = 0; i < today.length; i++) {
      final lesson = today[i];
      // Уроки в одно и то же время не дублировать.
      if (previousEnd != null && lesson.start.isBefore(previousEnd)) continue;
      if (previousEnd == null) {
        add(lesson.start.subtract(const Duration(minutes: 30)), lesson.start,
            'До первого урока', lesson.what);
      } else if (lesson.start.isAfter(previousEnd)) {
        add(previousEnd, lesson.start, 'До урока', 'Дальше: ${lesson.what}');
      }
      final last = !today.skip(i + 1).any((next) => !next.start.isBefore(lesson.end));
      add(lesson.start, lesson.end, last ? 'До конца уроков' : 'До перемены', lesson.what);
      previousEnd = lesson.end;
    }
  }
  return slots;
}
