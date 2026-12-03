/// Display formatting shared by the live, summary and detail screens.
String formatClock(num seconds) {
  final s = seconds.round();
  final h = s ~/ 3600, m = (s % 3600) ~/ 60, sec = s % 60;
  String two(int v) => v.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '${two(m)}:${two(sec)}';
}

String formatPace(int? secPerKm) {
  if (secPerKm == null || secPerKm <= 0 || secPerKm >= 3600) return '–:––';
  return '${secPerKm ~/ 60}:${(secPerKm % 60).toString().padLeft(2, '0')}';
}

String formatKm(num meters) => (meters / 1000).toStringAsFixed(meters >= 100000 ? 1 : 2);

String formatKmh(num mps) => (mps * 3.6).toStringAsFixed(1);

/// "5 minutes 32 seconds" for the voice coach.
String spokenDuration(int seconds) {
  final h = seconds ~/ 3600, m = (seconds % 3600) ~/ 60, s = seconds % 60;
  return [
    if (h > 0) '$h ${h == 1 ? 'hour' : 'hours'}',
    if (m > 0) '$m ${m == 1 ? 'minute' : 'minutes'}',
    if (s > 0 || (h == 0 && m == 0)) '$s ${s == 1 ? 'second' : 'seconds'}',
  ].join(' ');
}
