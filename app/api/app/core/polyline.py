"""Encoded polylines (Google format, precision 5) and route helpers for GPS activities.

Kept dependency-free: routes are only drawn and trimmed, never queried spatially, so PostGIS
is not needed. Mirrors `app/mobile/lib/features/activity/engine/polyline_codec.dart`.
"""
from __future__ import annotations

import math

Point = tuple[float, float]  # (lat, lng)

_R = 6371008.8


def encode(points: list[Point], precision: int = 5) -> str:
    factor = 10**precision
    out: list[str] = []
    prev_lat = prev_lng = 0

    def enc(v: int) -> None:
        v = ~(v << 1) if v < 0 else v << 1
        while v >= 0x20:
            out.append(chr((0x20 | (v & 0x1F)) + 63))
            v >>= 5
        out.append(chr(v + 63))

    for lat, lng in points:
        ilat, ilng = round(lat * factor), round(lng * factor)
        enc(ilat - prev_lat)
        enc(ilng - prev_lng)
        prev_lat, prev_lng = ilat, ilng
    return "".join(out)


def decode(encoded: str, precision: int = 5) -> list[Point]:
    """Raises ValueError on malformed input (client data is untrusted)."""
    factor = float(10**precision)
    points: list[Point] = []
    i = lat = lng = 0
    n = len(encoded)

    def dec() -> int:
        nonlocal i
        result = shift = 0
        while True:
            if i >= n:
                raise ValueError("truncated polyline")
            b = ord(encoded[i]) - 63
            i += 1
            if b < 0 or b > 63:
                raise ValueError("invalid polyline character")
            result |= (b & 0x1F) << shift
            shift += 5
            if b < 0x20:
                break
            if shift > 60:
                raise ValueError("polyline value too long")
        return ~(result >> 1) if result & 1 else result >> 1

    while i < n:
        lat += dec()
        lng += dec()
        p = (lat / factor, lng / factor)
        if not (-90 <= p[0] <= 90 and -180 <= p[1] <= 180):
            raise ValueError("coordinate out of range")
        points.append(p)
    return points


def haversine_m(a: Point, b: Point) -> float:
    la1, lo1, la2, lo2 = map(math.radians, (a[0], a[1], b[0], b[1]))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 2 * _R * math.asin(min(1.0, math.sqrt(h)))


def simplify(points: list[Point], tolerance_m: float) -> list[Point]:
    """Douglas–Peucker in a local equirectangular projection."""
    if len(points) < 3:
        return list(points)
    lat0 = math.radians(points[0][0])
    xy = [(math.radians(p[1]) * _R * math.cos(lat0), math.radians(p[0]) * _R) for p in points]
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        ax, ay = xy[a]
        bx, by = xy[b]
        dx, dy = bx - ax, by - ay
        len2 = dx * dx + dy * dy
        best, idx = 0.0, -1
        for i in range(a + 1, b):
            px, py = xy[i]
            if len2 == 0:
                d = math.hypot(px - ax, py - ay)
            else:
                t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / len2))
                d = math.hypot(px - (ax + t * dx), py - (ay + t * dy))
            if d > best:
                best, idx = d, i
        if idx != -1 and best > tolerance_m:
            keep[idx] = True
            stack.extend(((a, idx), (idx, b)))
    return [p for p, k in zip(points, keep) if k]


def trim_ends(points: list[Point], meters: float) -> list[Point]:
    """Drop the part of the route within `meters` of its start and of its end, so a public map
    doesn't reveal where someone lives or works. Returns [] when nothing would be left."""
    if meters <= 0 or len(points) < 2:
        return list(points)
    start, end = points[0], points[-1]
    first = next((i for i, p in enumerate(points) if haversine_m(p, start) > meters), None)
    last = next((i for i in range(len(points) - 1, -1, -1) if haversine_m(points[i], end) > meters), None)
    if first is None or last is None or first > last:
        return []
    return points[first : last + 1]


def route_length_m(points: list[Point]) -> float:
    return sum(haversine_m(points[i - 1], points[i]) for i in range(1, len(points)))
