import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart';
import 'package:mobile/core/api/api_error.dart';
import 'package:mobile/features/activity/engine/polyline_codec.dart';
import 'package:mobile/features/health/data/health_workouts.dart';
import 'package:mobile/features/health/providers/workout_sync_provider.dart';
import 'package:mobile/features/personal/data/history_import.dart';
import 'package:mobile/features/personal/views/history_import_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_personal.dart';

const _header = 'Activity ID,Activity Date,Activity Name,Activity Type,Activity Description,Elapsed Time,Distance,Max Heart Rate,Filename,'
    'Elapsed Time,Moving Time,Distance,Elevation Gain,Average Heart Rate,Calories';

/// A run due east, 3 m every second, with [points] fixes.
String _gpx({int points = 700, String start = '2025-12-05T01:20:30Z'}) {
  final t0 = DateTime.parse(start);
  final b = StringBuffer('<?xml version="1.0"?><gpx xmlns="http://www.topografix.com/GPX/1/1"><trk><name>Marina loop</name><type>running</type><trkseg>');
  for (var i = 0; i < points; i++) {
    b.write('<trkpt lat="13.05" lon="${80.28 + i * 3 / 108440}"><ele>5</ele><time>${t0.add(Duration(seconds: i)).toIso8601String()}</time></trkpt>');
  }
  b.write('</trkseg></trk></gpx>');
  return b.toString();
}

Uint8List _zip(Map<String, List<int>> files) {
  final a = Archive();
  files.forEach((name, data) => a.addFile(ArchiveFile.bytes(name, Uint8List.fromList(data))));
  return ZipEncoder().encodeBytes(a);
}

class _Watch implements HealthWorkoutSource {
  _Watch(this.workouts, {this.granted = true});
  List<HealthWorkout> workouts;
  bool granted;
  int reads = 0;
  @override
  Future<bool> hasPermission() async => granted;
  @override
  Future<bool> requestPermission() async => granted;
  @override
  Future<List<HealthWorkout>> read(DateTime from, DateTime to) async {
    reads++;
    return workouts;
  }
}

HealthWorkout _run(String id) =>
    HealthWorkout(id: id, type: 'running', label: 'Run', start: DateTime(2026, 12, 1, 6), end: DateTime(2026, 12, 1, 6, 30), distanceMeters: 5000, calories: 300);

void main() {
  test('CSV: quotes, commas and line breaks inside a field', () {
    expect(parseCsv('a,"b, ""c""\nd",e\r\n1,,3\n\n'), [
      ['a', 'b, "c"\nd', 'e'],
      ['1', '', '3'],
    ]);
  });

  test('Strava: seconds and metres come from the second columns, dates are UTC', () {
    final found = stravaActivities('$_header\n'
        '101,"Dec 5, 2025, 1:20:30\u202FAM","Easy, slow run",Run,,1900,5.02,171,,1900.0,1800.0,5020.5,12.4,150.6,350.0\n'
        '102,"Dec 6, 2025, 2:00:00 AM",Gym,Weight Training,,3600,0,,,3600.0,3000.0,0.0,,,\n'
        '103,"Dec 7, 2025, 2:00:00 AM",Zwift,Virtual Ride,,3600,20,,,3600.0,3600.0,20000,,,\n'
        '104,not a date,Broken,Run,,10,1,,,10,10,1000,,,\n');
    expect(found.unreadable, 1);
    final [run, gym, ride] = found.activities;
    expect(run['client_ref'], 'strava-101');
    expect(run['title'], 'Easy, slow run');
    expect(run['started_at'], '2025-12-05T01:20:30.000Z');
    expect(run['duration_seconds'], 1900);
    expect(run['moving_seconds'], 1800);
    expect(run['distance_meters'], 5020.5);
    expect(run['avg_pace_sec_per_km'], 359);
    expect(run['avg_heart_rate'], 151);
    expect(run['visibility'], 'private');
    expect(run['source'], 'import');
    expect(gym['activity_type'], 'strength');
    expect(gym.containsKey('distance_meters'), isFalse);
    expect(ride['session_type'], 'indoor');
  });

  test('Strava zip: routes from GPX, plain and gzipped; FIT keeps its numbers', () {
    final csv = '$_header\n'
        '1,"Dec 5, 2025, 1:20:30 AM",Run A,Run,,720,2.1,,activities/1.gpx,720,700,2100,,,\n'
        '2,"Dec 6, 2025, 1:20:30 AM",Run B,Run,,720,2.1,,activities/2.gpx.gz,720,700,2100,,,\n'
        '3,"Dec 7, 2025, 1:20:30 AM",Run C,Run,,720,2.1,,activities/3.fit.gz,720,700,2100,,,\n'
        '4,"Dec 8, 2025, 1:20:30 AM",Run D,Run,,720,2.1,,activities/4.gpx,720,700,2100,,,\n';
    final found = parseHistoryFile(_zip({
      'activities.csv': utf8.encode(csv),
      'activities/1.gpx': utf8.encode(_gpx()),
      'activities/2.gpx.gz': GZipEncoder().encodeBytes(utf8.encode(_gpx())),
      'activities/3.fit.gz': [1, 2, 3],
      'activities/4.gpx': utf8.encode('<gpx><broken'),
    }));
    expect(found.activities.map((a) => a['stream'] != null), [true, true, false, false]);
    final a = found.activities.first;
    final stream = a['stream'] as Map;
    expect((stream['times'] as List).length, decodePolyline(stream['polyline'] as String).length);
    expect(a['distance_meters'], 2100); // Strava's own figure stays
    expect((a['splits'] as List).length, greaterThanOrEqualTo(2));
    expect((a['best_efforts'] as Map)['1k'], closeTo(333, 6));
  });

  test('a single GPX file, and the same file twice', () {
    final bytes = Uint8List.fromList(utf8.encode(_gpx()));
    final a = parseHistoryFile(bytes).activities.single;
    expect(a['title'], 'Marina loop');
    expect(a['source'], 'import');
    expect(a['distance_meters'] as num, closeTo(2097, 25));
    expect(parseHistoryFile(bytes).activities.single['client_ref'], a['client_ref']);
    expect(() => parseHistoryFile(Uint8List.fromList(utf8.encode('<gpx><trk/></gpx>'))), throwsA(isA<ImportFormatException>()));
  });

  test('MyFitnessPal: one entry per meal, other meals become snacks', () {
    const csv = 'Date,Meal,Calories,Fat (g),Saturated Fat,Carbohydrates (g),Fiber,Protein (g)\n'
        '2025-11-01,Breakfast,420.5,10,3,60,5,22\n'
        '2025-11-01,Snacks,150,5,1,20,1,3\n'
        '2025-11-01,Pre-workout,100,0,0,25,0,0\n'
        '2025-11-02,Dinner,0,0,0,0,0,0\n';
    final days = parseHistoryFile(_zip({'File-Export/Nutrition-Summary-2025.csv': utf8.encode(csv)})).foodDays;
    expect(days, [
      {'logged_on': '2025-11-01', 'meal_slot': 'breakfast', 'calories': 420.5, 'protein_g': 22.0, 'carbs_g': 60.0, 'fat_g': 10.0},
      {'logged_on': '2025-11-01', 'meal_slot': 'snacks', 'calories': 250.0, 'protein_g': 3.0, 'carbs_g': 45.0, 'fat_g': 5.0},
    ]);
  });

  test('other files say what is wrong', () {
    for (final bytes in [utf8.encode('name,phone\nA,1'), _zip({'photo.txt': [1]}), <int>[0x50, 0x4B, 3, 4, 9]]) {
      expect(() => parseHistoryFile(Uint8List.fromList(bytes)), throwsA(isA<ImportFormatException>()));
    }
  });

  test('batches stay small when activities carry routes', () {
    final plain = List.generate(120, (i) => <String, dynamic>{'client_ref': '$i'});
    expect(activityBatches(plain).map((b) => b.length), [50, 50, 20]);
    final heavy = List.generate(4, (i) => <String, dynamic>{'stream': {'polyline': 'x' * 1000000, 'times': List.filled(50000, 1)}});
    expect(activityBatches(heavy).map((b) => b.length), [1, 1, 1, 1]);
  });

  testWidgets('choose, check, add: a refused row does not cost the others', (tester) async {
    final repo = FakePersonalRepo()
      ..onSync = (rows) {
        if (rows.any((r) => r['client_ref'] == 'strava-3')) throw ApiError(message: 'bad', statusCode: 422);
        return (rows.length, 0);
      };
    final csv = [
      _header,
      for (var i = 1; i <= 5; i++) '$i,"Dec $i, 2025, 1:20:30 AM",Run $i,Run,,1800,5,,,1800,1800,5000,,,',
    ].join('\n');
    await pumpPersonal(tester, const HistoryImportView(), repo, size: const Size(360, 780), overrides: [
      historyFilePickerProvider.overrideWithValue(() async => Uint8List.fromList(utf8.encode(csv))),
    ]);
    await snap(tester, 'import_start');
    await tester.runAsync(() async {
      await tester.tap(find.text('Choose file'));
      await Future<void>.delayed(const Duration(milliseconds: 1500));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('5 activities'), findsOneWidget);
    expect(repo.synced, isEmpty); // nothing is sent before the person says so
    await snap(tester, 'import_found');
    await tester.tap(find.text('Add to Repsi'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Added 4. 1 could not be read.'), findsOneWidget);
    expect(repo.synced.map((s) => s['client_ref']), ['strava-1', 'strava-2', 'strava-4', 'strava-5']);
    await snap(tester, 'import_done');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 6));
  });

  group('watch workouts', () {
    test('off until turned on, then each workout is sent once', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = FakePersonalRepo();
      final watch = _Watch([_run('a')]);
      final n = WorkoutSyncNotifier(watch, repo, prefs);
      expect(await n.sync(force: true), 0);
      expect(watch.reads, 0);

      await n.enable();
      expect(n.state.enabled, isTrue);
      expect(n.state.added, 1);
      expect(repo.synced.single['client_ref'], 'health-a');
      expect(repo.synced.single['source'], 'health');
      expect(repo.synced.single['duration_seconds'], 1800);

      watch.workouts = [_run('a'), _run('b')];
      expect(await n.sync(), 0); // too soon
      expect(await n.sync(force: true), 1);
      expect(repo.synced.map((s) => s['client_ref']), ['health-a', 'health-b']);

      await n.disable();
      expect(await n.sync(force: true), 0);
      expect(WorkoutSyncNotifier(watch, repo, prefs).state.enabled, isFalse);
    });

    test('refused access stays off; a failed send is tried again', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = FakePersonalRepo();
      final watch = _Watch([_run('a')], granted: false);
      final n = WorkoutSyncNotifier(watch, repo, prefs);
      await n.enable();
      expect(n.state.enabled, isFalse);
      expect(n.state.error, isNotNull);

      watch.granted = true;
      repo.onSync = (_) => throw ApiError(message: 'offline');
      await n.enable();
      expect(n.state.error, isNotNull);
      repo.onSync = null;
      expect(await n.sync(), 1);
    });

    test('what the phone stores becomes the right activity', () {
      HealthDataPoint point(HealthWorkoutActivityType t, {int minutes = 30}) => HealthDataPoint(
            uuid: 'u1',
            value: WorkoutHealthValue(workoutActivityType: t, totalDistance: 5000, totalEnergyBurned: 300),
            type: HealthDataType.WORKOUT,
            unit: HealthDataUnit.NO_UNIT,
            dateFrom: DateTime(2026, 12, 1, 6),
            dateTo: DateTime(2026, 12, 1, 6, minutes),
            sourcePlatform: HealthPlatformType.googleHealthConnect,
            sourceDeviceId: '',
            sourceId: '',
            sourceName: '',
          );
      expect(workoutFromPoint(point(HealthWorkoutActivityType.RUNNING))!.toActivity()['title'], 'Morning run');
      expect(workoutFromPoint(point(HealthWorkoutActivityType.RUNNING_TREADMILL))!.sessionType, 'indoor');
      expect(workoutFromPoint(point(HealthWorkoutActivityType.STRENGTH_TRAINING))!.type, 'strength');
      expect(workoutFromPoint(point(HealthWorkoutActivityType.TABLE_TENNIS))!.sessionType, 'Table tennis');
      expect(workoutFromPoint(point(HealthWorkoutActivityType.RUNNING, minutes: 0)), isNull);
    });
  });
}
