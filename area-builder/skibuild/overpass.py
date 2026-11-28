"""Overpass API client with mirrors, exponential backoff and an on-disk cache."""
from __future__ import annotations

import hashlib
import json
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from .config import CACHE_DIR, USER_AGENT
from .geo import BBox

ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]

LIFT_TYPES = (
    "cable_car|gondola|mixed_lift|chair_lift|drag_lift|t-bar|j-bar|platter|"
    "rope_tow|magic_carpet"
)
HUT_AMENITIES = "restaurant|bar|cafe|pub|fast_food|biergarten"


def relation_bbox_query(relation_id: int) -> str:
    return f"[out:json][timeout:60];relation({relation_id});out tags bb;"


def features_query(bbox: BBox) -> str:
    """Pistes, piste relations, lifts and huts inside the bbox, with geometry."""
    min_lon, min_lat, max_lon, max_lat = bbox
    b = f"{min_lat},{min_lon},{max_lat},{max_lon}"
    return (
        f"[out:json][timeout:180][bbox:{b}];"
        "("
        'way["piste:type"="downhill"];'
        'relation["piste:type"="downhill"];'
        f'way["aerialway"~"^({LIFT_TYPES})$"];'
        f'nwr["amenity"~"^({HUT_AMENITIES})$"];'
        'nwr["tourism"="alpine_hut"];'
        ");"
        "out geom;"
    )


def run(query: str, *, use_cache: bool = True, cache_dir: Path = CACHE_DIR,
        max_attempts: int = 6) -> dict:
    """Run a query, trying each endpoint with exponential backoff."""
    key = hashlib.sha256(query.encode()).hexdigest()[:16]
    cache_file = cache_dir / f"overpass-{key}.json"
    if use_cache and cache_file.exists():
        return json.loads(cache_file.read_text(encoding="utf-8"))

    body = urllib.parse.urlencode({"data": query}).encode()
    delay = 5.0
    last_error = "unknown"
    for attempt in range(max_attempts):
        endpoint = ENDPOINTS[attempt % len(ENDPOINTS)]
        req = urllib.request.Request(
            endpoint, data=body, headers={"User-Agent": USER_AGENT}, method="POST"
        )
        try:
            with urllib.request.urlopen(req, timeout=240) as r:
                raw = r.read()
            data = json.loads(raw)
            if "elements" not in data:
                raise ValueError(data.get("remark", "no elements in response"))
            cache_dir.mkdir(parents=True, exist_ok=True)
            cache_file.write_bytes(raw)
            return data
        except (urllib.error.URLError, TimeoutError, ValueError, json.JSONDecodeError) as e:
            last_error = f"{endpoint}: {e}"
            print(f"  Overpass poging {attempt + 1} mislukt ({last_error}); "
                  f"opnieuw over {delay:.0f} s")
            time.sleep(delay)
            delay = min(delay * 2, 120)
    raise RuntimeError(f"Overpass niet bereikbaar na {max_attempts} pogingen: {last_error}")


def relation_bbox(relation_id: int, **kwargs) -> BBox:
    data = run(relation_bbox_query(relation_id), **kwargs)
    rel = next(e for e in data["elements"] if e["type"] == "relation")
    b = rel["bounds"]
    return (b["minlon"], b["minlat"], b["maxlon"], b["maxlat"])
