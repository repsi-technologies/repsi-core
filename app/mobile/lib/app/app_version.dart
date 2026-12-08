/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.7');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'One app for everyone: your personal home and tabs stay the same, and joining a gym adds its pass, fees, trainer and plan to it',
  'Gym setup asks for your member sections and lets you invite trainers by REP ID; add a section right from the approval screen',
  'Owners see fees owed on the dashboard, can send themselves a test reminder, and learn why a member was not reached',
  'Android: a home screen widget with today\'s steps, streak and water, and alerts in the notification shade',
  'Fixes: the goal question is asked once per account, and the sidebar highlights the page you are on',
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
