import 'dart:convert';

import '../data/local_store.dart';
import '../engine/activity_kind.dart';
import '../engine/run_plan.dart';
import '../engine/track_point.dart';

/// One line in the journal of the recording in progress.
sealed class JournalEvent {
  const JournalEvent();
  Map<String, Object?> toJson();

  static JournalEvent? fromJson(Map<String, dynamic> j) => switch (j['e']) {
        'start' => JournalStart(
            clientRef: j['ref'] as String,
            kind: ActivityKind.values.byName(j['kind'] as String),
            startedAt: DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt(), isUtc: true),
            plan: RunPlan.fromJson(j['plan'] as Map<String, dynamic>?),
          ),
        'fix' => JournalFix(TrackPoint.fromJson(j)),
        'pause' => JournalPause(DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt(), isUtc: true)),
        'resume' => JournalResume(DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt(), isUtc: true)),
        _ => null,
      };
}

class JournalStart extends JournalEvent {
  final String clientRef;
  final ActivityKind kind;
  final DateTime startedAt;
  final RunPlan plan;
  const JournalStart({required this.clientRef, required this.kind, required this.startedAt, this.plan = const RunPlan()});
  @override
  Map<String, Object?> toJson() =>
      {'e': 'start', 'ref': clientRef, 'kind': kind.name, 't': startedAt.millisecondsSinceEpoch, 'plan': plan.toJson()};
}

class JournalFix extends JournalEvent {
  final TrackPoint point;
  const JournalFix(this.point);
  @override
  Map<String, Object?> toJson() => {'e': 'fix', ...point.toJson()};
}

class JournalPause extends JournalEvent {
  final DateTime at;
  const JournalPause(this.at);
  @override
  Map<String, Object?> toJson() => {'e': 'pause', 't': at.millisecondsSinceEpoch};
}

class JournalResume extends JournalEvent {
  final DateTime at;
  const JournalResume(this.at);
  @override
  Map<String, Object?> toJson() => {'e': 'resume', 't': at.millisecondsSinceEpoch};
}

/// Append-only log of the recording in progress (JSON lines). If the phone kills the app mid-run,
/// replaying it rebuilds the activity exactly. Fixes are buffered and written every few seconds,
/// so at most that much of the route can be lost; pause/resume are written immediately.
class RecordingJournal {
  RecordingJournal(this._store);

  static const fileName = 'current.jsonl';
  final LocalTextStore _store;
  final List<JournalEvent> _buffer = [];

  Future<void> begin(JournalStart start) async {
    _buffer.clear();
    await _store.write(fileName, '${jsonEncode(start.toJson())}\n');
  }

  void add(JournalEvent e) => _buffer.add(e);

  Future<void> flush() async {
    if (_buffer.isEmpty) return;
    final lines = _buffer.map((e) => jsonEncode(e.toJson())).join('\n');
    _buffer.clear();
    await _store.append(fileName, '$lines\n');
  }

  /// Events of an unfinished recording, or null if there is none. A torn last line (crash mid-
  /// write) is skipped, not fatal.
  Future<List<JournalEvent>?> load() async {
    final raw = await _store.read(fileName);
    if (raw == null || raw.trim().isEmpty) return null;
    final events = <JournalEvent>[];
    for (final line in const LineSplitter().convert(raw)) {
      if (line.trim().isEmpty) continue;
      try {
        final e = JournalEvent.fromJson(jsonDecode(line) as Map<String, dynamic>);
        if (e != null) events.add(e);
      } catch (_) {
        // torn write: ignore this line
      }
    }
    if (events.isEmpty || events.first is! JournalStart) return null;
    return events;
  }

  Future<void> clear() async {
    _buffer.clear();
    await _store.delete(fileName);
  }
}
