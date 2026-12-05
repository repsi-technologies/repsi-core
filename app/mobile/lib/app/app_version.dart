/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.3');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Live notifications: unread badge on the bell, pop-up with sound and vibration, browser alerts',
  'Switch between Personal and Gym (or Trainer) mode with one tap on your home screen',
  'Add trainers by REP ID or by scanning the QR on their profile (long-press your REP ID to show it)',
  'Shop: picks for your goal, featured deals, ratings, grid layout',
  'Simpler workout summary (top weight instead of summed volume), back button and one Settings page with Light / Dark / System',
];

/// -1, 0 or 1 comparing dotted versions numerically ("0.10.0" > "0.9.3").
int compareVersions(String a, String b) {
  List<int> parts(String v) => v.split('+').first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0).compareTo(i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}
