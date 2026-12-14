"""Area definitions and paths."""
from __future__ import annotations

import json
from dataclasses import dataclass, field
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
    # OSM objects whose combined bounds make the area, e.g. "relation/15072985".
    osm_objects: list[str]
    padding_km: float
    version: int
    # Emergency numbers shown in the app: [{"label", "number", "note"?}].
    emergency: list[dict] = field(default_factory=list)
    # Ski areas found by name (landuse=winter_sports) near osm_objects, for
    # parts whose OSM id is not known yet, e.g. ["Zauchensee"].
    osm_named: list[str] = field(default_factory=list)
    # How far around osm_objects to look for osm_named.
    search_km: float = 15.0


OSM_OBJECT_TYPES = ("node", "way", "relation")


def parse_osm_object(ref: str) -> tuple[str, int]:
    kind, _, num = ref.partition("/")
    if kind not in OSM_OBJECT_TYPES or not num.isdigit():
        raise ValueError(f"ongeldig OSM-object: {ref!r} (verwacht bv. 'way/123')")
    return kind, int(num)


def load_areas(path: Path = SOURCE_FILE) -> dict[str, AreaSource]:
    data = json.loads(path.read_text(encoding="utf-8"))
    areas = {}
    for raw in data["areas"]:
        objects = list(raw["osm_objects"])
        for ref in objects:
            parse_osm_object(ref)
        area = AreaSource(
            id=raw["id"],
            name=raw["name"],
            region=raw["region"],
            places=list(raw["places"]),
            osm_objects=objects,
            padding_km=float(raw.get("padding_km", 1.0)),
            version=int(raw["version"]),
            emergency=[_emergency(e) for e in raw.get("emergency", [])],
            osm_named=[str(n).strip() for n in raw.get("osm_named", []) if str(n).strip()],
            search_km=float(raw.get("search_km", 15.0)),
        )
        areas[area.id] = area
    return areas


def _emergency(raw: dict) -> dict:
    number = str(raw["number"]).strip()
    if not number or not all(ch.isdigit() or ch in "+ " for ch in number):
        raise ValueError(f"ongeldig noodnummer: {number!r}")
    kind = raw.get("kind", "emergency")
    if kind not in ("emergency", "lift"):
        raise ValueError(f"onbekend soort nummer: {kind!r}")
    entry = {"kind": kind, "label": str(raw["label"]).strip(), "number": number}
    if raw.get("note"):
        entry["note"] = str(raw["note"]).strip()
    return entry
