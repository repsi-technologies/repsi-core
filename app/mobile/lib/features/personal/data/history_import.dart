import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:intl/intl.dart';
import 'package:xml/xml.dart';

import '../../activity/data/activity_payload.dart';
import '../../activity/engine/activity_kind.dart';
import '../../activity/engine/track_accumulator.dart';
import '../../activity/engine/track_point.dart';
import '../../activity/recording/activity_recorder.dart';

/// What a Strava or MyFitnessPal export file holds, ready to send. Everything is read on the phone.
class HistoryImport {
  const HistoryImport({this.activities = const [], this.foodDays = const [], this.unreadable = 0});

  final List<Map<String, dynamic>> activities; // bodies for /personal/activities/sync
  final List<Map<String, dynamic>> foodDays; // entries for /personal/nutrition/food-logs/import
  final int unreadable;

  bool get isEmpty => activities.isEmpty && foodDays.isEmpty;
}

/// The file isn't one we can read; [message] says what to do.
class ImportFormatException implements Exception {
  const ImportFormatException(this.message);
  final String message;
}

/// Runs in the background ([compute]): takes the picked file as it is.
HistoryImport parseHistoryFile(Uint8List bytes) {
  if (bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4B) return _fromZip(bytes);
  final text = _text(bytes);
  if (text.trimLeft().startsWith('<')) {
    final run = activityFromGpx(text, clientRef: 'gpx-${_hash(bytes)}');
    if (run == null) throw const ImportFormatException('This route file has no times in it, so it can\'t be added as an activity.');
    return HistoryImport(activities: [run]);
  }
  return _fromCsv(text);
}

HistoryImport _fromZip(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const ImportFormatException('This zip file could not be opened. Download it again and retry.');
  }
  final strava = zip.files.where((f) => f.isFile && f.name.split('/').last == 'activities.csv').firstOrNull;
  if (strava != null) {
    final files = {for (final f in zip.files) if (f.isFile) f.name: f};
    return stravaActivities(_text(strava.readBytes()!), route: (name) {
      final f = files[name] ?? files.entries.where((e) => e.key.endsWith('/$name')).map((e) => e.value).firstOrNull;
      if (f == null) return null;
      final data = f.readBytes();
      if (data == null) return null;
      if (name.endsWith('.gpx')) return _text(data);
      if (name.endsWith('.gpx.gz')) return _text(GZipDecoder().decodeBytes(data));
      return null; // .fit and .tcx: the numbers come from the CSV, without a map
    });
  }
  for (final f in zip.files) {
    if (f.isFile && f.name.toLowerCase().contains('nutrition-summary')) return HistoryImport(foodDays: myFitnessPalDays(_text(f.readBytes()!)));
  }
  throw const ImportFormatException('This zip has no Strava or MyFitnessPal history in it.');
}

HistoryImport _fromCsv(String text) {
  final header = (parseCsv(text).firstOrNull ?? const []).map((h) => h.trim().toLowerCase()).toSet();
  if (header.contains('activity id') && header.contains('activity date')) return stravaActivities(text);
  if (header.contains('date') && header.contains('meal') && header.contains('calories')) return HistoryImport(foodDays: myFitnessPalDays(text));
  throw const ImportFormatException(
      'This is not a Strava or MyFitnessPal export we can read. If your Strava is not in English, switch it to English, request the export again and retry.');
}

String _text(List<int> bytes) {
  final s = utf8.decode(bytes, allowMalformed: true);
  return s.startsWith('\uFEFF') ? s.substring(1) : s;
}

/// The same file always gets the same reference, so choosing it twice adds it once.
String _hash(List<int> bytes) => '${getCrc32(bytes).toRadixString(16)}-${bytes.length}';

/// RFC 4180: quoted fields may hold commas, quotes ("") and line breaks.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  final field = StringBuffer();
  var quoted = false;
  void endField() {
    row.add(field.toString());
    field.clear();
  }

  void endRow() {
    endField();
    if (row.length > 1 || row.first.isNotEmpty) rows.add(row);
    row = [];
  }

  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (quoted) {
      if (c != '"') {
        field.write(c);
      } else if (i + 1 < text.length && text[i + 1] == '"') {
        field.write('"');
        i++;
      } else {
        quoted = false;
      }
    } else if (c == '"') {
      quoted = true;
    } else if (c == ',') {
      endField();
    } else if (c == '\n') {
      endRow();
    } else if (c != '\r') {
      field.write(c);
    }
  }
  if (field.isNotEmpty || row.isNotEmpty) endRow();
  return rows;
}

// ── Strava ──

(String, String?) _stravaType(String raw) {
  final t = raw.toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
  if (t == 'virtualrun') return ('running', 'indoor');
  if (t == 'virtualride') return ('cycling', 'indoor');
  if (t.endsWith('run')) return ('running', null);
  if (t.endsWith('ride') || t == 'velomobile' || t == 'handcycle') return ('cycling', null);
  return switch (t) {
    'walk' => ('walking', null),
    'hike' || 'snowshoe' => ('hiking', null),
    'swim' => ('swimming', null),
    'yoga' || 'pilates' => ('yoga', null),
    'weighttraining' => ('strength', null),
    'highintensityintervaltraining' || 'crossfit' => ('hiit', null),
    'badminton' || 'tennis' || 'tabletennis' || 'squash' || 'pickleball' || 'racquetball' || 'soccer' || 'football' || 'golf' || 'cricket' || 'basketball' || 'volleyball' => ('sports', raw),
    _ => ('custom', raw.isEmpty ? null : raw),
  };
}

final _stravaDates = [DateFormat('MMM d, yyyy, h:mm:ss a', 'en_US'), DateFormat('d MMM yyyy, HH:mm:ss', 'en_US'), DateFormat('yyyy-MM-dd HH:mm:ss', 'en_US')];

DateTime? _stravaDate(String s) {
  // Newer exports put a narrow no-break space before AM/PM. "Sept" is what some English locales write.
  final clean = s.replaceAll(RegExp(r'[\u202F\u00A0]'), ' ').replaceFirst('Sept ', 'Sep ').trim();
  for (final f in _stravaDates) {
    final d = f.tryParseUtc(clean);
    if (d != null) return d;
  }
  return null;
}

/// Rows of Strava's `activities.csv`. [route] gives the GPX text of an activity's file, when there is one.
HistoryImport stravaActivities(String csv, {String? Function(String fileName)? route}) {
  final rows = parseCsv(csv);
  if (rows.length < 2) return const HistoryImport();
  final header = [for (final h in rows.first) h.trim().toLowerCase()];
  // "Elapsed Time" and "Distance" appear twice: first as shown in the app, then in seconds and metres.
  final first = header.indexOf, last = header.lastIndexOf;
  final distanceInMetres = last('distance') != first('distance');
  final out = <Map<String, dynamic>>[];
  var unreadable = 0;

  for (final r in rows.skip(1)) {
    String cell(int i) => i < 0 || i >= r.length ? '' : r[i].trim();
    double? number(int i) => double.tryParse(cell(i).replaceAll(',', ''));
    final id = cell(first('activity id'));
    final started = _stravaDate(cell(first('activity date')));
    final elapsed = number(last('elapsed time'))?.round() ?? 0;
    if (id.isEmpty || started == null || elapsed <= 0) {
      unreadable++;
      continue;
    }
    final (type, session) = _stravaType(cell(first('activity type')));
    final duration = elapsed.clamp(1, 86400);
    final moving = number(first('moving time'))?.round();
    final metres = (number(last('distance')) ?? 0) * (distanceInMetres ? 1 : 1000);
    final name = cell(first('activity name'));
    final local = started.toLocal();
    int? heart(String key) {
      final v = number(first(key))?.round();
      return v != null && v >= 20 && v <= 250 ? v : null;
    }

    final body = <String, dynamic>{
      'activity_type': type,
      if (session != null) 'session_type': session.length > 64 ? session.substring(0, 64) : session,
      'title': name.isEmpty ? 'Strava activity' : (name.length > 150 ? name.substring(0, 150) : name),
      'started_at': started.toIso8601String(),
      'performed_on': DateFormat('yyyy-MM-dd').format(local),
      'duration_seconds': duration,
      if (moving != null && moving > 0) 'moving_seconds': moving.clamp(1, duration),
      if (metres > 0 && metres <= 500000) 'distance_meters': double.parse(metres.toStringAsFixed(1)),
      if (metres > 0 && moving != null && moving > 0) ...{
        'avg_pace_sec_per_km': (moving / metres * 1000).round().clamp(0, 36000),
        'avg_speed_kmh': double.parse((metres / moving * 3.6).clamp(0, 200).toStringAsFixed(2)),
      },
      if ((number(first('elevation gain')) ?? -1) >= 0) 'elevation_gain_m': number(first('elevation gain'))!.clamp(0, 20000),
      if ((number(first('calories')) ?? 0) > 0) 'calories_kcal': number(first('calories'))!.clamp(0, 20000).round(),
      if (heart('average heart rate') != null) 'avg_heart_rate': heart('average heart rate'),
      if (heart('max heart rate') != null) 'max_heart_rate': heart('max heart rate'),
      'visibility': 'private',
      'is_private': true,
      'source': 'import',
      'client_ref': 'strava-$id',
    };
    final file = cell(first('filename'));
    if (route != null && file.isNotEmpty && session != 'indoor') {
      try {
        final gpx = route(file);
        final track = gpx == null ? null : activityFromGpx(gpx, clientRef: '', type: type);
        // The route must belong to this row: its clock can't run longer than the activity.
        if (track != null && ((track['stream'] as Map)['times'] as List).last as int <= duration + 60) {
          for (final k in const ['stream', 'splits', 'best_efforts', 'best_pace_sec_per_km', 'max_speed_kmh']) {
            if (track[k] != null) body[k] = track[k];
          }
        }
      } catch (_) {
        // A damaged route file never costs the activity itself.
      }
    }
    out.add(body);
  }
  return HistoryImport(activities: out, unreadable: unreadable);
}

// ── GPX ──

/// One activity from a GPX track with times, measured the same way as a run recorded in the app.
Map<String, dynamic>? activityFromGpx(String text, {required String clientRef, String? type}) {
  final XmlDocument doc;
  try {
    doc = XmlDocument.parse(text);
  } on XmlException {
    return null;
  }
  String? child(XmlElement e, String name) => e.childElements.where((c) => c.localName == name).firstOrNull?.innerText.trim();
  final points = <TrackPoint>[];
  for (final e in doc.descendantElements.where((e) => e.localName == 'trkpt')) {
    final lat = double.tryParse(e.getAttribute('lat') ?? ''), lng = double.tryParse(e.getAttribute('lon') ?? '');
    final time = DateTime.tryParse(child(e, 'time') ?? '');
    if (lat == null || lng == null || time == null || lat.abs() > 90 || lng.abs() > 180) continue;
    points.add(TrackPoint(lat: lat, lng: lng, time: time.toUtc(), accuracy: 5, altitude: double.tryParse(child(e, 'ele') ?? '')));
  }
  if (points.length < 2) return null;
  final trk = doc.descendantElements.where((e) => e.localName == 'trk').firstOrNull;
  final sport = type ?? _stravaType(trk == null ? '' : child(trk, 'type') ?? '').$1;
  final kind = switch (sport) { 'cycling' => ActivityKind.ride, 'walking' => ActivityKind.walk, 'hiking' => ActivityKind.hike, _ => ActivityKind.run };
  final track = TrackAccumulator(kind);
  // The server keeps up to 50,000 points; a very long file is thinned evenly.
  final step = (points.length / 45000).ceil();
  for (var i = 0; i < points.length; i += step) {
    track.add(points[i]);
  }
  if (track.allPoints.length < 2) return null;
  final started = points.first.time, ended = points.last.time;
  final elapsed = ended.difference(started).inSeconds;
  if (elapsed <= 0 || elapsed > 86400) return null;
  final name = trk == null ? null : child(trk, 'name');
  final body = buildActivityPayload(
    FinishedRecording(clientRef: clientRef, kind: kind, startedAt: started, finishedAt: ended, elapsedSeconds: elapsed, track: track),
    ActivityDetails(title: name == null ? '' : (name.length > 150 ? name.substring(0, 150) : name)),
  );
  return {...body, 'performed_on': DateFormat('yyyy-MM-dd').format(started.toLocal()), 'source': 'import'};
}

// ── MyFitnessPal ──

/// Meals per day from MyFitnessPal's "Nutrition Summary" CSV.
List<Map<String, dynamic>> myFitnessPalDays(String csv) {
  final rows = parseCsv(csv);
  if (rows.length < 2) return const [];
  final header = [for (final h in rows.first) h.trim().toLowerCase()];
  int col(String start) => header.indexWhere((h) => h == start || h.startsWith('$start ('));
  final date = col('date'), meal = col('meal'), kcal = col('calories'), protein = col('protein'), carbs = col('carbohydrates'), fat = col('fat');
  // Several rows can land in one meal (custom meals go to snacks), so add them up.
  final byMeal = <(String, String), List<double>>{};
  for (final r in rows.skip(1)) {
    String cell(int i) => i < 0 || i >= r.length ? '' : r[i].trim();
    double number(int i) => (double.tryParse(cell(i).replaceAll(',', '')) ?? 0).clamp(0, 1e6).toDouble();
    final day = DateTime.tryParse(cell(date));
    if (day == null || number(kcal) <= 0) continue;
    final name = cell(meal).toLowerCase();
    final slot = name.contains('breakfast') ? 'breakfast' : name.contains('lunch') ? 'lunch' : name.contains('dinner') ? 'dinner' : 'snacks';
    final sum = byMeal.putIfAbsent((DateFormat('yyyy-MM-dd').format(day), slot), () => [0, 0, 0, 0]);
    for (final (i, c) in [kcal, protein, carbs, fat].indexed) {
      sum[i] += number(c);
    }
  }
  double cap(double v, double max) => double.parse(v.clamp(0, max).toStringAsFixed(1));
  return [
    for (final MapEntry(key: (day, slot), value: v) in byMeal.entries)
      {'logged_on': day, 'meal_slot': slot, 'calories': cap(v[0], 10000), 'protein_g': cap(v[1], 1000), 'carbs_g': cap(v[2], 2000), 'fat_g': cap(v[3], 1000)},
  ];
}

/// Splits activities into requests the server accepts: 50 at a time and about 3 MB with routes.
List<List<Map<String, dynamic>>> activityBatches(List<Map<String, dynamic>> all, {int maxCount = 50, int maxChars = 3000000}) {
  final out = <List<Map<String, dynamic>>>[];
  var size = 0;
  for (final a in all) {
    final stream = a['stream'] as Map?;
    // The route is nearly all of the size: its line, a time and a height per point.
    final chars = 1500 + (stream == null ? 0 : (stream['polyline'] as String).length + (stream['times'] as List).length * 14) + ((a['splits'] as List?)?.length ?? 0) * 90;
    if (out.isEmpty || out.last.length >= maxCount || size + chars > maxChars) {
      out.add([]);
      size = 0;
    }
    out.last.add(a);
    size += chars;
  }
  return out;
}
