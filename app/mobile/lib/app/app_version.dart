/// This build's version. Release builds pass `--dart-define=APP_VERSION=x.y.z` from the git tag;
/// the default is kept equal to the current release for local builds.
const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '0.3.0');

/// Shown once after updating to [appVersion] (works offline; the server list wins when newer).
const whatsNew = [
  'Member photos on lists, profiles and attendance, with a clear Paid, Due or Expired label on each person',
  'Check in at the entrance by typing a mobile number on a tablet: open Check-in Tablets to set one up',
  "Gym events, today's birthdays, and member counts by group and by plan",
  'A new black and white look with bigger headlines, larger photos and a redrawn app icon',
  'Fixes: payments recorded at the desk now clear what a member owes, and adding a member keeps their name',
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
