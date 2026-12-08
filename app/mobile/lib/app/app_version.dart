/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.8');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Sections can carry their own monthly fee, set during gym setup or from settings, and approving a member uses it automatically',
  'Fee reminders, the dues list and the member export can be narrowed to one section',
  'Payment screenshots are read for the UTR and amount, and the gym is warned when they do not match the dues',
  'Members can download a receipt for every paid fee',
  'Fixes: the sign-in code boxes work with screen readers, and the control center opens from the app already signed in',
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
