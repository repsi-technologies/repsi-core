/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.3.1');

/// True in the bundle uploaded to Google Play (`--dart-define=PLAY_STORE=true`). Play updates the app
/// itself and doesn't allow downloads or payments that bypass it, so that build shows neither.
const isPlayStoreBuild = bool.fromEnvironment('PLAY_STORE');
const playStoreUrl = 'https://play.google.com/store/apps/details?id=app.repsi.mobile';

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Sign in with Google first, then your mobile number, then email and password. A new mobile sign-up needs only your name',
  'Add a member or trainer with just a name and mobile number: they sign in with that number, no password to share. If they already use REPSI, enter their REPSI ID',
  'Privacy policy and Delete account are now in Settings for everyone',
  "Today's check-ins, busiest time and visit streaks now follow your gym's own clock, so early morning visits count on the right day",
  'Fixes: the renewals list opens when a member has no email, and shows each member once',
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
