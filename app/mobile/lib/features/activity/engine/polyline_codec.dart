import 'dart:math' as math;

import 'track_point.dart';

typedef LatLngPair = ({double lat, double lng});

/// Google encoded polyline (precision 5 ≈ 1.1 m). ~4–6 bytes per point instead of ~40 as JSON.
String encodePolyline(Iterable<LatLngPair> points, {int precision = 5}) {
  final factor = math.pow(10, precision);
  final out = StringBuffer();
  var prevLat = 0, prevLng = 0;
  void enc(int v) {
    // Plain arithmetic, not `~` and `<<`: on the web those give unsigned 32-bit numbers, so
    // every step west or south would be wrong.
    var x = v < 0 ? -v * 2 - 1 : v * 2;
    while (x >= 0x20) {
      out.writeCharCode((0x20 | (x & 0x1f)) + 63);
      x >>= 5;
    }
    out.writeCharCode(x + 63);
  }

  for (final p in points) {
    final lat = (p.lat * factor).round();
    final lng = (p.lng * factor).round();
    enc(lat - prevLat);
    enc(lng - prevLng);
    prevLat = lat;
    prevLng = lng;
  }
  return out.toString();
}

List<LatLngPair> decodePolyline(String encoded, {int precision = 5}) {
  final factor = math.pow(10, precision).toDouble();
  final out = <LatLngPair>[];
  var i = 0, lat = 0, lng = 0;
  int dec() {
    var result = 0, shift = 0, b = 0;
    do {
      b = encoded.codeUnitAt(i++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    return (result & 1) != 0 ? -(result >> 1) - 1 : result >> 1;
  }

  while (i < encoded.length) {
    lat += dec();
    lng += dec();
    out.add((lat: lat / factor, lng: lng / factor));
  }
  return out;
}

/// Douglas–Peucker in a local metric projection: drops points that change the line by less
/// than [toleranceMeters]. Used for the feed/summary map (owner keeps the full stream).
List<T> simplify<T>(List<T> pts, double toleranceMeters, LatLngPair Function(T) at) {
  if (pts.length < 3) return List.of(pts);
  final lat0 = at(pts.first).lat * math.pi / 180;
  const r = 6371008.8;
  final xy = [
    for (final p in pts)
      (x: at(p).lng * math.pi / 180 * r * math.cos(lat0), y: at(p).lat * math.pi / 180 * r)
  ];
  final keep = List<bool>.filled(pts.length, false)
    ..[0] = true
    ..[pts.length - 1] = true;
  final stack = <(int, int)>[(0, pts.length - 1)];
  while (stack.isNotEmpty) {
    final (a, b) = stack.removeLast();
    var maxD = 0.0;
    var idx = -1;
    final ax = xy[a].x, ay = xy[a].y, bx = xy[b].x, by = xy[b].y;
    final dx = bx - ax, dy = by - ay;
    final len2 = dx * dx + dy * dy;
    for (var i = a + 1; i < b; i++) {
      double d;
      if (len2 == 0) {
        d = math.sqrt(math.pow(xy[i].x - ax, 2) + math.pow(xy[i].y - ay, 2));
      } else {
        final t = (((xy[i].x - ax) * dx + (xy[i].y - ay) * dy) / len2).clamp(0.0, 1.0);
        d = math.sqrt(math.pow(xy[i].x - (ax + t * dx), 2) + math.pow(xy[i].y - (ay + t * dy), 2));
      }
      if (d > maxD) {
        maxD = d;
        idx = i;
      }
    }
    if (idx != -1 && maxD > toleranceMeters) {
      keep[idx] = true;
      stack
        ..add((a, idx))
        ..add((idx, b));
    }
  }
  return [for (var i = 0; i < pts.length; i++) if (keep[i]) pts[i]];
}

LatLngPair pairOf(TrackPoint p) => (lat: p.lat, lng: p.lng);
