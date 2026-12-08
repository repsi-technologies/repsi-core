/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.5');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Gym setup verifies your mobile on WhatsApp (and your email) before the gym is created: no unverified numbers',
  'Add all your membership plans, how many trainers you need and the features you want while setting up',
  'Add UPI ID, UPI number, payment QR and bank details during setup so members can pay from day one',
  'Web: no more blank lists after sign-in, and the sign-in page goes straight to login with the right colours',
  'Super admin: the global members list loads again',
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
