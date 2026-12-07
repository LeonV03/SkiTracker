"""Tiles, fonts, manifest, zip and areas.json."""
from __future__ import annotations

import datetime as dt
import hashlib
import json
import urllib.parse
import urllib.request
import zipfile
from pathlib import Path

from .config import CACHE_DIR, USER_AGENT
from .style import FONTS, build_style

PROTOMAPS_BUILDS = "https://build-metadata.protomaps.dev/builds.json"
PROTOMAPS_BASE = "https://build.protomaps.com/"
MAPTERHORN_PLANET = "https://download.mapterhorn.com/planet.pmtiles"

BASEMAP_MAXZOOM = 15
TERRAIN_MAXZOOM = 12

# Latin, Latin Extended and general punctuation: enough for Austrian names.
GLYPH_RANGES = ["0-255", "256-511", "8192-8447"]
GLYPH_BASE = "https://protomaps.github.io/basemaps-assets/fonts/"

SOURCES = [
    {"name": "OpenStreetMap", "use": "pistes, liften, hutten, basiskaart",
     "license": "ODbL 1.0", "url": "https://www.openstreetmap.org/copyright"},
    {"name": "Protomaps", "use": "basiskaart (vector tiles)",
     "license": "ODbL 1.0 (data), BSD-3 (schema)", "url": "https://protomaps.com"},
    {"name": "Mapterhorn", "use": "reliëf (hoogtedata)",
     "license": "zie bronvermelding", "url": "https://mapterhorn.com/attribution"},
    {"name": "Noto Sans", "use": "lettertype kaartlabels",
     "license": "SIL Open Font License 1.1", "url": "https://fonts.google.com/noto"},
]

ATTRIBUTION_TEXT = "© OpenStreetMap · Protomaps · Mapterhorn"


def _get(url: str, timeout: int = 60) -> bytes:
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read()


def latest_protomaps_build() -> str:
    builds = json.loads(_get(PROTOMAPS_BUILDS))
    return PROTOMAPS_BASE + builds[-1]["key"]


def fetch_glyphs(dest: Path, cache_dir: Path = CACHE_DIR) -> None:
    for font in FONTS:
        for rng in GLYPH_RANGES:
            cached = cache_dir / "fonts" / font / f"{rng}.pbf"
            if not cached.exists():
                cached.parent.mkdir(parents=True, exist_ok=True)
                cached.write_bytes(_get(f"{GLYPH_BASE}{urllib.parse.quote(font)}/{rng}.pbf"))
            target = dest / "fonts" / font / f"{rng}.pbf"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(cached.read_bytes())


def bbox_center(bbox: tuple) -> tuple[float, float]:
    return (round((bbox[0] + bbox[2]) / 2, 5), round((bbox[1] + bbox[3]) / 2, 5))


def write_style(work_dir: Path, name: str, bbox: tuple) -> None:
    style = build_style(name, bbox_center(bbox), bbox)
    (work_dir / "style.json").write_text(
        json.dumps(style, ensure_ascii=False, indent=1), encoding="utf-8")


def _sha256(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def package_files(work_dir: Path) -> list[Path]:
    return sorted(p for p in work_dir.rglob("*") if p.is_file() and p.name != "manifest.json")


def write_manifest(work_dir: Path, area, bbox: tuple, stats: dict, basemap_url: str,
                   today: dt.date | None = None) -> dict:
    today = today or dt.date.today()
    files = [{"path": p.relative_to(work_dir).as_posix(),
              "bytes": p.stat().st_size,
              "sha256": _sha256(p)} for p in package_files(work_dir)]
    manifest = {
        "format": 1,
        "id": area.id,
        "name": area.name,
        "region": area.region,
        "places": area.places,
        "version": area.version,
        "bbox": list(bbox),
        "center": list(bbox_center(bbox)),
        "created": today.isoformat(),
        "osm_objects": area.osm_objects,
        "basemap_build": basemap_url.rsplit("/", 1)[-1],
        "zoom": {"basemap_max": BASEMAP_MAXZOOM, "terrain_max": TERRAIN_MAXZOOM},
        "stats": stats,
        "emergency": list(getattr(area, "emergency", []) or []),
        "attribution": ATTRIBUTION_TEXT,
        "sources": SOURCES,
        "style": {"file": "style.json", "area_dir_token": "{{AREA_DIR}}"},
        "files": files,
        "total_bytes": sum(f["bytes"] for f in files),
    }
    (work_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    return manifest


def make_zip(work_dir: Path, zip_path: Path) -> Path:
    zip_path.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path, "w") as z:
        for p in [work_dir / "manifest.json", *package_files(work_dir)]:
            # PMTiles and glyphs are already compressed.
            method = zipfile.ZIP_STORED if p.suffix in (".pmtiles", ".pbf") else zipfile.ZIP_DEFLATED
            z.write(p, p.relative_to(work_dir).as_posix(), compress_type=method)
    return zip_path


def update_areas_index(index_path: Path, area, bbox: tuple, zip_path: Path,
                       today: dt.date | None = None) -> dict:
    """Add or replace this area in areas.json. The zip url is relative to areas.json."""
    today = today or dt.date.today()
    index = {"version": 1, "areas": []}
    if index_path.exists():
        index = json.loads(index_path.read_text(encoding="utf-8"))
    entry = {
        "id": area.id,
        "name": area.name,
        "region": area.region,
        "places": area.places,
        "version": area.version,
        "bbox": list(bbox),
        "url": zip_path.name,
        "size_mb": round(zip_path.stat().st_size / 1_000_000, 1),
        "sha256": _sha256(zip_path),
        "updated": today.isoformat(),
    }
    index["areas"] = [a for a in index.get("areas", []) if a["id"] != area.id] + [entry]
    index["areas"].sort(key=lambda a: a["name"])
    index_path.write_text(json.dumps(index, ensure_ascii=False, indent=2), encoding="utf-8")
    return entry
