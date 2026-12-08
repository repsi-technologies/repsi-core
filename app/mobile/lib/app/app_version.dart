/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.2.6');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Member sections: group members your way (day scholars by age, hostellers, batches) and filter by them',
  'Members see the fee they owe and send the payment screenshot; a rejected proof says why and can be sent again',
  'Turn WhatsApp fee reminders on or off from the payments page',
  'Super admin control center opens again from the app, with its own sign-in when needed',
  'Fixes: refreshing a page keeps you on it, dialog titles show in dark mode, notifications open the right screen',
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
