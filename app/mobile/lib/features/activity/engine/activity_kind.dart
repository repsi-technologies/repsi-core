/// What the user is recording. Maps onto the API's `activity_type` (+ `session_type` for indoor).
enum ActivityKind {
  run('running', 'Run', usesGps: true),
  walk('walking', 'Walk', usesGps: true),
  hike('hiking', 'Hike', usesGps: true),
  ride('cycling', 'Ride', usesGps: true),
  indoorRun('running', 'Indoor run', usesGps: false),
  indoorRide('cycling', 'Indoor ride', usesGps: false);

  const ActivityKind(this.apiType, this.label, {required this.usesGps});

  final String apiType;
  final String label;
  final bool usesGps;

  String? get apiSessionType => usesGps ? null : 'Indoor';

  bool get isCycling => apiType == 'cycling';

  bool get isRun => apiType == 'running';

  /// Pace (min/km) for foot sports, speed (km/h) for rides.
  bool get showsPace => !isCycling;

  /// Fastest believable sustained speed (m/s); faster fixes are GPS jumps, not the athlete.
  double get maxSpeedMps => switch (this) {
        run || indoorRun => 12.5, // ~2:13 /km, faster than world-record 400 m pace
        walk || hike => 4.5,
        ride || indoorRide => 33.0, // ~120 km/h, fast downhill
      };

  /// Below this smoothed speed the athlete is treated as stopped (auto-pause, moving time).
  double get stoppedBelowMps => switch (this) {
        run || indoorRun => 0.9,
        walk || hike => 0.35,
        ride || indoorRide => 1.4,
      };

  /// MET for calorie estimates (Compendium of Physical Activities), by moving speed.
  double metFor(double speedMps) {
    final kmh = speedMps * 3.6;
    return switch (this) {
      run || indoorRun => kmh < 8 ? 8.0 : kmh < 11 ? 9.8 : kmh < 14 ? 11.5 : 12.8,
      walk => kmh < 4 ? 2.8 : kmh < 5.6 ? 3.5 : 4.3,
      hike => 6.0,
      ride || indoorRide => kmh < 16 ? 4.0 : kmh < 22 ? 6.8 : kmh < 26 ? 8.0 : 10.0,
    };
  }

  static ActivityKind fromApi(String type, {String? sessionType}) {
    final indoor = sessionType?.toLowerCase() == 'indoor';
    return switch (type) {
      'running' || 'jogging' => indoor ? indoorRun : run,
      'walking' => walk,
      'hiking' => hike,
      'cycling' => indoor ? indoorRide : ride,
      _ => run,
    };
  }
}
