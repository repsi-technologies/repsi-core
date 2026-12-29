/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.1.3');

/// True in the bundle uploaded to Google Play (`--dart-define=PLAY_STORE=true`). Play updates the app
/// itself and doesn't allow downloads or payments that bypass it, so that build shows neither.
const isPlayStoreBuild = bool.fromEnvironment('PLAY_STORE');
const playStoreUrl = 'https://play.google.com/store/apps/details?id=app.repsi.mobile';

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'The Growth plan now covers any number of members, with 10 trainers and 10 staff per branch',
  'Growth and Pro include free setup: we set up your account and bring in your member list',
  'On my.repsi.app, billing opens in its own tab, so your place in Repsi stays open',
  'On my.repsi.app, a business without an active plan can choose one from its home screen',
  "If a payment page can't open, Repsi says so clearly and nothing is charged",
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
