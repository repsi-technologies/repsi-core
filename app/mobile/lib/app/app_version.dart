/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.4');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Approve join requests with a plan, joining date, next due date, dues, trainer and category in one step',
  'The sidebar stays on every page on tablets and computers, with a button to hide it to icons',
  'College gyms: hostellers with no fee, roll numbers, duplicate UTR check, bulk approvals, vacation freeze',
  'WhatsApp reminder the day before fees are due, plus reminders on the due date and when overdue',
  'Super admin: gyms and users open the full control center (lifetime free, approvals, audit)',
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
