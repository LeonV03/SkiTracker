"""Overpass API client with mirrors, exponential backoff and an on-disk cache."""
from __future__ import annotations

import hashlib
import json
import os
import re
import socket
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from .config import CACHE_DIR, USER_AGENT, parse_osm_object
from .geo import BBox

try:
    # Verify TLS with the OS certificate store. Python's bundled OpenSSL rejects
    # overpass-api.de's chain on Windows ("certificate has expired").
    import truststore

    truststore.inject_into_ssl()
except ImportError:  # pragma: no cover
    pass

if os.environ.get("OVERPASS_IPV4") == "1":
    # CI runners without IPv6: overpass-api.de answered "Network is unreachable".
    _getaddrinfo = socket.getaddrinfo

    def _ipv4_first(host, *args, **kwargs):
        infos = _getaddrinfo(host, *args, **kwargs)
        v4 = [i for i in infos if i[0] == socket.AF_INET]
        return v4 or infos

    socket.getaddrinfo = _ipv4_first

ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]

# Servers schedule queries with a small declared timeout/maxsize sooner.
QUERY_SETTINGS = "[out:json][timeout:90][maxsize:134217728]"

LIFT_TYPES = (
    "cable_car|gondola|mixed_lift|chair_lift|drag_lift|t-bar|j-bar|platter|"
    "rope_tow|magic_carpet"
)
HUT_AMENITIES = "restaurant|bar|cafe|pub|fast_food|biergarten"


def objects_bbox_query(refs: list[str]) -> str:
    """Bounds of OSM objects like ["relation/15072985", "way/341994406"]."""
    parts = "".join(f"{kind}({num});" for kind, num in (parse_osm_object(r) for r in refs))
    return f"[out:json][timeout:60];({parts});out tags bb;"


def named_areas_query(names: list[str], around: BBox) -> str:
    """Ski areas (landuse=winter_sports) whose name contains one of `names`."""
    min_lon, min_lat, max_lon, max_lat = around
    b = f"{min_lat},{min_lon},{max_lat},{max_lon}"
    pattern = "|".join(re.escape(n) for n in names)
    return (f'[out:json][timeout:60];'
            f'(wr["landuse"="winter_sports"]["name"~"{pattern}",i]({b}););out tags bb;')


def named_areas(names: list[str], around: BBox, **kwargs) -> tuple[BBox, list[str]]:
    """Combined bounds of the ski areas named `names` inside `around`, and
    which objects they are ("way/123 Zauchensee"). Fails if a name has none."""
    data = run(named_areas_query(names, around), **kwargs)
    found = [e for e in data["elements"] if "bounds" in e]
    for n in names:
        if not any(n.lower() in e.get("tags", {}).get("name", "").lower() for e in found):
            raise RuntimeError(
                f"Geen skigebied met naam '{n}' gevonden (landuse=winter_sports). "
                f"Zoek het op openstreetmap.org en zet het id in osm_objects.")
    bs = [e["bounds"] for e in found]
    bbox = (min(b["minlon"] for b in bs), min(b["minlat"] for b in bs),
            max(b["maxlon"] for b in bs), max(b["maxlat"] for b in bs))
    refs = [f"{e['type']}/{e['id']} {e.get('tags', {}).get('name', '')}".strip() for e in found]
    return bbox, refs


def union_bbox(a: BBox, b: BBox) -> BBox:
    return (min(a[0], b[0]), min(a[1], b[1]), max(a[2], b[2]), max(a[3], b[3]))


def _query(bbox: BBox, body: str) -> str:
    min_lon, min_lat, max_lon, max_lat = bbox
    b = f"{min_lat},{min_lon},{max_lat},{max_lon}"
    return f"{QUERY_SETTINGS}[bbox:{b}];({body});out geom;"


def features_queries(bbox: BBox) -> dict[str, str]:
    """Separate, lighter queries for pistes, lifts and huts (busy servers time out on one big one)."""
    return {
        "pistes": _query(bbox, 'way["piste:type"="downhill"];relation["piste:type"="downhill"];'),
        "lifts": _query(bbox, f'way["aerialway"~"^({LIFT_TYPES})$"];'),
        "huts": _query(bbox, f'nwr["amenity"~"^({HUT_AMENITIES})$"];nwr["tourism"="alpine_hut"];'),
    }


def fetch_features(bbox: BBox, **kwargs) -> dict:
    """Run all feature queries and merge them into one Overpass-style response."""
    elements: list[dict] = []
    seen: set[tuple[str, int]] = set()
    for name, query in features_queries(bbox).items():
        print(f"      {name} ...")
        for e in run(query, **kwargs)["elements"]:
            key = (e["type"], e["id"])
            if key not in seen:
                seen.add(key)
                elements.append(e)
    return {"elements": elements}


def run(query: str, *, use_cache: bool = True, cache_dir: Path = CACHE_DIR,
        max_attempts: int = int(os.environ.get("OVERPASS_ATTEMPTS", "6"))) -> dict:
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
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read()
            try:
                data = json.loads(raw)
            except json.JSONDecodeError:
                # Busy servers answer with an HTML page: show what it says.
                text = raw[:300].decode("utf-8", "replace").replace("\n", " ")
                raise ValueError(f"geen JSON: {text}")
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


def objects_bbox(refs: list[str], **kwargs) -> BBox:
    """Combined bounds of the given OSM objects. Fails if one is missing."""
    data = run(objects_bbox_query(refs), **kwargs)
    found = {f"{e['type']}/{e['id']}": e["bounds"] for e in data["elements"] if "bounds" in e}
    missing = [r for r in refs if r not in found]
    if missing:
        raise RuntimeError(f"OSM-objecten niet gevonden: {', '.join(missing)}")
    bs = list(found.values())
    return (min(b["minlon"] for b in bs), min(b["minlat"] for b in bs),
            max(b["maxlon"] for b in bs), max(b["maxlat"] for b in bs))
