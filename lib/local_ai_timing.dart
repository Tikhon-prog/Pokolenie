import 'package:flutter/foundation.dart';

/// Monotonic, privacy-safe timings for local model startup and inference.
///
/// Only stage names and numeric diagnostics are accepted. Prompts, responses,
/// chat history and personal data are never passed to this logger.
class LocalAiTiming {
  LocalAiTiming(this.event)
      : id = ++_nextRunId,
        _watch = Stopwatch()..start();

  static int _nextRunId = 0;

  final int id;
  final String event;
  final Stopwatch _watch;
  Duration get elapsed => _watch.elapsed;

  final Map<String, Object> _values = <String, Object>{};
  bool _finished = false;

  void addDuration(String name, Duration duration) {
    if (_finished) return;
    _values['${name}_ms'] = duration.inMilliseconds;
  }

  void addValue(String name, Object? value) {
    if (_finished || value == null) return;
    if (value is num || value is bool || (name == 'result' && value is String)) {
      _values[name] = value;
    }
  }

  void finish() {
    if (_finished) return;
    _finished = true;
    final fields = _values.entries
        .map((entry) => '${entry.key}=${entry.value}')
        .join(' ');
    debugPrint(
      '[Поколение AI] ai_timing run=$id event=$event '
      'total_ms=${_watch.elapsedMilliseconds}'
      '${fields.isEmpty ? '' : ' $fields'}',
    );
  }
}
