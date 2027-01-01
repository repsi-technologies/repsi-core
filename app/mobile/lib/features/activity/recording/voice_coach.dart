import 'package:flutter_tts/flutter_tts.dart';

import '../engine/activity_kind.dart';
import '../widgets/activity_format.dart';

/// Speaks a short update at every kilometre (every 5 km on rides). Silent unless enabled.
class VoiceCoach {
  VoiceCoach({FlutterTts? tts}) : _tts = tts;

  FlutterTts? _tts;
  int _announced = 0;
  bool _goalSaid = false;
  bool enabled = true;

  void reset() {
    _announced = 0;
    _goalSaid = false;
  }

  Future<void> say(String text) async {
    if (!enabled) return;
    try {
      final tts = _tts ??= FlutterTts();
      await tts.setSpeechRate(0.5);
      // Duck other audio (music) instead of stopping it.
      await tts.setIosAudioCategory(IosTextToSpeechAudioCategory.playback,
          [IosTextToSpeechAudioCategoryOptions.duckOthers, IosTextToSpeechAudioCategoryOptions.mixWithOthers]);
      await tts.speak(text);
    } catch (_) {
      // No TTS engine on this device: recording continues silently.
    }
  }

  /// Called on every update; speaks when a new kilometre (or 5 km) mark is passed.
  void onProgress({required ActivityKind kind, required double distance, required int elapsed, required int? avgPace, required double avgSpeed, int? lastKmPace, double? goalMeters}) {
    final reached = goalMeters != null && !_goalSaid && distance >= goalMeters;
    if (reached) _goalSaid = true;
    final goal = reached ? 'Goal reached. Well done.' : '';
    final step = kind.isCycling ? 5000 : 1000;
    final marks = distance ~/ step;
    if (marks <= _announced) {
      if (reached) say(goal);
      return;
    }
    _announced = marks;
    final km = marks * step ~/ 1000;
    final effort = kind.showsPace && avgPace != null
        ? '${lastKmPace == null ? '' : 'Last kilometre ${lastKmPace ~/ 60} ${lastKmPace % 60}. '}Average pace ${avgPace ~/ 60} ${avgPace % 60} per kilometre.'
        : 'Average speed ${formatKmh(avgSpeed)} kilometres per hour.';
    say('$km ${km == 1 ? 'kilometre' : 'kilometres'}. Time ${spokenDuration(elapsed)}. $effort${goal.isEmpty ? '' : ' $goal'}');
  }
}
