"""Area definitions and paths."""
from __future__ import annotations

import json
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CACHE_DIR = ROOT / "cache"
OUTPUT_DIR = ROOT / "output"
BIN_DIR = ROOT / "bin"
SOURCE_FILE = ROOT / "areas_source.json"

# Generic client name; Overpass asks automated clients to identify themselves.
USER_AGENT = "SkiTracker-area-builder/0.1 (+offline ski map packages)"


@dataclass(frozen=True)
class AreaSource:
    id: str
    name: str
    region: str
    places: list[str]
    osm_relation: int
    padding_km: float
    version: int


def load_areas(path: Path = SOURCE_FILE) -> dict[str, AreaSource]:
    data = json.loads(path.read_text(encoding="utf-8"))
    areas = {}
    for raw in data["areas"]:
        area = AreaSource(
            id=raw["id"],
            name=raw["name"],
            region=raw["region"],
            places=list(raw["places"]),
            osm_relation=int(raw["osm_relation"]),
            padding_km=float(raw.get("padding_km", 1.0)),
            version=int(raw["version"]),
        )
        areas[area.id] = area
    return areas
