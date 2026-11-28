"""Small geometry helpers. Good enough at ski-area scale (tens of km)."""
from __future__ import annotations

import math

EARTH_RADIUS_M = 6_371_000.0

# (min_lon, min_lat, max_lon, max_lat)
BBox = tuple[float, float, float, float]


def pad_bbox(bbox: BBox, km: float) -> BBox:
    """Grow a bbox by `km` on every side."""
    min_lon, min_lat, max_lon, max_lat = bbox
    dlat = km / 111.32
    mid_lat = math.radians((min_lat + max_lat) / 2)
    dlon = km / (111.32 * max(math.cos(mid_lat), 1e-6))
    return (
        round(min_lon - dlon, 5),
        round(min_lat - dlat, 5),
        round(max_lon + dlon, 5),
        round(max_lat + dlat, 5),
    )


def haversine_m(lon1: float, lat1: float, lon2: float, lat2: float) -> float:
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp = p2 - p1
    dl = math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.asin(math.sqrt(a))


def point_segment_distance_m(
    p: tuple[float, float], a: tuple[float, float], b: tuple[float, float]
) -> float:
    """Distance from point p to segment a-b; all (lon, lat)."""
    lat0 = math.radians(p[1])
    kx = math.cos(lat0) * EARTH_RADIUS_M * math.pi / 180
    ky = EARTH_RADIUS_M * math.pi / 180
    px, py = p[0] * kx, p[1] * ky
    ax, ay = a[0] * kx, a[1] * ky
    bx, by = b[0] * kx, b[1] * ky
    dx, dy = bx - ax, by - ay
    seg2 = dx * dx + dy * dy
    t = 0.0 if seg2 == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / seg2))
    cx, cy = ax + t * dx, ay + t * dy
    return math.hypot(px - cx, py - cy)


def point_line_distance_m(p: tuple[float, float], line: list[tuple[float, float]]) -> float:
    if len(line) == 1:
        return haversine_m(p[0], p[1], line[0][0], line[0][1])
    return min(point_segment_distance_m(p, line[i], line[i + 1]) for i in range(len(line) - 1))


def line_length_m(line: list[tuple[float, float]]) -> float:
    return sum(
        haversine_m(line[i][0], line[i][1], line[i + 1][0], line[i + 1][1])
        for i in range(len(line) - 1)
    )


def centroid(coords: list[tuple[float, float]]) -> tuple[float, float]:
    n = len(coords)
    return (sum(c[0] for c in coords) / n, sum(c[1] for c in coords) / n)
