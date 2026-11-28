"""Elevation lookup from a terrarium-encoded PMTiles archive (Mapterhorn)."""
from __future__ import annotations

import io
import math
from pathlib import Path

from PIL import Image
from pmtiles.reader import MmapSource, Reader


def terrarium_to_m(r: int, g: int, b: int) -> float:
    return r * 256 + g + b / 256 - 32768


def lonlat_to_tile_px(lon: float, lat: float, z: int, tile_size: int) -> tuple[int, int, float, float]:
    """Tile x/y plus fractional pixel position inside that tile (Web Mercator)."""
    n = 2 ** z
    x = (lon + 180) / 360 * n
    lat_r = math.radians(lat)
    y = (1 - math.asinh(math.tan(lat_r)) / math.pi) / 2 * n
    tx, ty = int(x), int(y)
    return tx, ty, (x - tx) * tile_size, (y - ty) * tile_size


class TerrainSampler:
    """Bilinear elevation sampling at the archive's max zoom."""

    def __init__(self, path: Path):
        self._file = open(path, "rb")
        self._reader = Reader(MmapSource(self._file))
        self.zoom = self._reader.header()["max_zoom"]
        self._tiles: dict[tuple[int, int], Image.Image | None] = {}

    def close(self) -> None:
        self._file.close()

    def _tile(self, x: int, y: int) -> Image.Image | None:
        key = (x, y)
        if key not in self._tiles:
            data = self._reader.get(self.zoom, x, y)
            self._tiles[key] = Image.open(io.BytesIO(data)).convert("RGB") if data else None
        return self._tiles[key]

    def _px(self, x: int, y: int, px: int, py: int, size: int) -> float | None:
        # Step into the neighbour tile when the 2x2 kernel crosses an edge.
        x += px // size
        y += py // size
        img = self._tile(x, y)
        if img is None:
            return None
        return terrarium_to_m(*img.getpixel((px % size, py % size)))

    def elevation(self, lon: float, lat: float) -> float:
        first = self._tile(*lonlat_to_tile_px(lon, lat, self.zoom, 1)[:2])
        if first is None:
            raise ValueError(f"geen hoogtedata voor {lon},{lat}")
        size = first.width
        tx, ty, fx, fy = lonlat_to_tile_px(lon, lat, self.zoom, size)
        fx, fy = fx - 0.5, fy - 0.5
        x0, y0 = math.floor(fx), math.floor(fy)
        dx, dy = fx - x0, fy - y0
        vals = []
        for oy in (0, 1):
            for ox in (0, 1):
                v = self._px(tx, ty, x0 + ox, y0 + oy, size)
                vals.append(v)
        if any(v is None for v in vals):
            return next(v for v in vals if v is not None)
        top = vals[0] * (1 - dx) + vals[1] * dx
        bottom = vals[2] * (1 - dx) + vals[3] * dx
        return top * (1 - dy) + bottom * dy
