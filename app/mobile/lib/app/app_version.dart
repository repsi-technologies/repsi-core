/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.0');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'GPS that keeps tracking: auto-reconnects and switches to raw satellite GPS when the signal drops',
  'Plan your week: pick muscles per day (e.g. Monday chest + biceps), add, remove and reorder exercises',
  'Edit water: remove a wrong glass, add any amount, change your daily goal',
  'AI coach with simple choices instead of chat, plus clearer free credits',
  'Owner tools in the app: trainers, classes, receipts, offers, reports, CRM, broadcasts, website, settings',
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
