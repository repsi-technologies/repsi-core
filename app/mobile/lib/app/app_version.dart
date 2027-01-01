/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.3.1');

/// True in the bundle uploaded to Google Play (`--dart-define=PLAY_STORE=true`). Play updates the app
/// itself and doesn't allow downloads or payments that bypass it, so that build shows neither.
const isPlayStoreBuild = bool.fromEnvironment('PLAY_STORE');
const playStoreUrl = 'https://play.google.com/store/apps/details?id=app.repsi.mobile';

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Share or save a picture of any walk, workout or day of steps, not only runs',
  'Tap a past activity in Progress to open it',
  'The shop shows every product, and only the categories that have some',
  "Gyms: switching staff or trainers back on now works, within your plan's limits",
  'The password box can always be edited, also after you show the password and go back to your email',
  'Shop pictures now show in the browser too, and show the whole product',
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
