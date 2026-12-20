/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.4.0');

/// True in the bundle uploaded to Google Play (`--dart-define=PLAY_STORE=true`). Play updates the app
/// itself and doesn't allow downloads or payments that bypass it, so that build shows neither.
const isPlayStoreBuild = bool.fromEnvironment('PLAY_STORE');
const playStoreUrl = 'https://play.google.com/store/apps/details?id=app.repsi.mobile';

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Everything REPSI does is now in this one app: the old dashboard on repsi.app is gone, and its links open here',
  'Members can book classes, join the waiting list and read documents their gym shares',
  'Owners: renewals due with WhatsApp reminders, check-in rules, staff roles, machines, importing members from a file, and approving several payments at once',
  'Trainers: client notes, planned sessions, programs and diet plans',
  'Workout programs can be built in the app, and leads from Instagram ads can be added to your CRM from a file',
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
