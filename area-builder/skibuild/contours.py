"""Contour lines from the terrain archive (Mapterhorn, terrarium) as GeoJSON.

Every 50 m a thin line, every 250 m a thicker "index" line with its height,
like a printed piste map. Made once when the package is built, so the phone
only draws lines (no terrain maths on the device).
"""
from __future__ import annotations

import io
import json
import math
from pathlib import Path

import numpy as np
from contourpy import contour_generator
from PIL import Image
from pmtiles.reader import MmapSource, Reader

from .elevation import lonlat_to_tile_px

INTERVAL_M = 50
INDEX_M = 250
# Smoothing of the elevation grid in pixels (z12 ≈ 13 m per pixel at 512 px tiles):
# removes staircase artefacts without moving the lines noticeably.
SMOOTH_PASSES = 2
# Line simplification tolerance in pixels, and the shortest line kept.
SIMPLIFY_PX = 0.6
MIN_POINTS = 6


def _terrarium(img: Image.Image) -> np.ndarray:
    a = np.asarray(img.convert("RGB"), dtype=np.float64)
    return a[..., 0] * 256 + a[..., 1] + a[..., 2] / 256 - 32768


def _box_blur(z: np.ndarray, passes: int) -> np.ndarray:
    for _ in range(passes):
        p = np.pad(z, 1, mode="edge")
        z = (p[:-2, :-2] + p[:-2, 1:-1] + p[:-2, 2:] + p[1:-1, :-2] + p[1:-1, 1:-1] + p[1:-1, 2:]
             + p[2:, :-2] + p[2:, 1:-1] + p[2:, 2:]) / 9
    return z


def _simplify(points: np.ndarray, tol: float) -> np.ndarray:
    """Douglas-Peucker on pixel coordinates (iterative, no recursion limit)."""
    if len(points) < 3:
        return points
    keep = np.zeros(len(points), dtype=bool)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        a, b = stack.pop()
        if b <= a + 1:
            continue
        seg = points[b] - points[a]
        rel = points[a + 1:b] - points[a]
        norm = math.hypot(*seg)
        cross = seg[0] * rel[:, 1] - seg[1] * rel[:, 0]
        d = np.abs(cross) / norm if norm > 0 else np.hypot(rel[:, 0], rel[:, 1])
        i = int(np.argmax(d))
        if d[i] > tol:
            keep[a + 1 + i] = True
            stack += [(a, a + 1 + i), (a + 1 + i, b)]
    return points[keep]


def elevation_grid(terrain: Path, bbox: tuple) -> tuple[np.ndarray, int, int, int, int]:
    """Stitched elevations covering [bbox] at the archive's max zoom.
    Returns (grid, zoom, tile size, first tile x, first tile y)."""
    with open(terrain, "rb") as f:
        reader = Reader(MmapSource(f))
        z = reader.header()["max_zoom"]
        x0, y0 = lonlat_to_tile_px(bbox[0], bbox[3], z, 1)[:2]
        x1, y1 = lonlat_to_tile_px(bbox[2], bbox[1], z, 1)[:2]
        size = None
        rows = []
        for ty in range(y0, y1 + 1):
            row = []
            for tx in range(x0, x1 + 1):
                data = reader.get(z, tx, ty)
                if data:
                    tile = _terrarium(Image.open(io.BytesIO(data)))
                    size = tile.shape[0]
                else:
                    tile = None
                row.append(tile)
            rows.append(row)
    if size is None:
        raise ValueError("geen hoogtedata in het reliëfbestand")
    blank = np.full((size, size), np.nan)
    grid = np.vstack([np.hstack([t if t is not None else blank for t in row]) for row in rows])
    return grid, z, size, x0, y0


def _px_to_lonlat(px: np.ndarray, z: int, size: int, x0: int, y0: int) -> list[list[float]]:
    n = 2 ** z
    x = x0 + px[:, 0] / size
    y = y0 + px[:, 1] / size
    lon = x / n * 360 - 180
    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * y / n))))
    return [[round(float(a), 5), round(float(b), 5)] for a, b in zip(lon, lat)]


def contour_features(terrain: Path, bbox: tuple) -> list[dict]:
    grid, z, size, x0, y0 = elevation_grid(terrain, bbox)
    # Missing tiles: fill with the mean so they do not draw a ring of lines.
    if np.isnan(grid).any():
        grid = np.where(np.isnan(grid), np.nanmean(grid), grid)
    grid = _box_blur(grid, SMOOTH_PASSES)
    gen = contour_generator(z=grid)
    lo = math.ceil(float(grid.min()) / INTERVAL_M) * INTERVAL_M
    hi = math.floor(float(grid.max()) / INTERVAL_M) * INTERVAL_M
    features = []
    for level in range(lo, hi + 1, INTERVAL_M):
        for line in gen.lines(level):
            # contourpy gives (x=column, y=row) in grid pixels; +0.5 = pixel centre.
            pts = _simplify(np.asarray(line, dtype=np.float64) + 0.5, SIMPLIFY_PX)
            if len(pts) < MIN_POINTS:
                continue
            features.append({
                "type": "Feature",
                "properties": {"ele": level, "index": level % INDEX_M == 0},
                "geometry": {"type": "LineString", "coordinates": _px_to_lonlat(pts, z, size, x0, y0)},
            })
    return features


def write_contours(work_dir: Path, bbox: tuple) -> int:
    """Writes contours.geojson next to terrain.pmtiles; returns the number of lines."""
    features = contour_features(work_dir / "terrain.pmtiles", bbox)
    (work_dir / "contours.geojson").write_text(
        json.dumps({"type": "FeatureCollection", "features": features}, separators=(",", ":")),
        encoding="utf-8")
    return len(features)
