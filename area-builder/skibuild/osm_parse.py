"""Turns an Overpass `out geom` response into pistes/lifts/huts GeoJSON."""
from __future__ import annotations

from collections import Counter
from dataclasses import dataclass, field

from .geo import centroid, point_line_distance_m

# Austrian norm: blue / red / black. Ski routes are orange and drawn dashed.
COLORS = {
    "blue": "#2563EB",
    "red": "#DC2626",
    "black": "#111827",
    "skiroute": "#EA580C",
    "unknown": "#6B7280",
}

DIFFICULTY_CLASS = {
    "novice": "blue",
    "easy": "blue",
    "intermediate": "red",
    "advanced": "black",
    "expert": "black",
    "freeride": "skiroute",
    "extreme": "skiroute",
}

# Huts further than this from any piste or lift are village restaurants.
HUT_MAX_DISTANCE_M = 150.0


@dataclass
class ParsedArea:
    pistes: list[dict] = field(default_factory=list)
    lifts: list[dict] = field(default_factory=list)
    huts: list[dict] = field(default_factory=list)

    def collections(self) -> dict[str, dict]:
        return {
            "pistes": _fc(self.pistes),
            "lifts": _fc(self.lifts),
            "huts": _fc(self.huts),
        }

    def stats(self) -> dict:
        per_class = Counter(f["properties"]["class"] for f in self.pistes)
        lift_types = Counter(f["properties"]["type"] for f in self.lifts)
        return {
            "pistes": len(self.pistes),
            "pistes_per_class": dict(sorted(per_class.items())),
            "lifts": len(self.lifts),
            "lift_types": dict(sorted(lift_types.items())),
            "huts": len(self.huts),
        }


def _fc(features: list[dict]) -> dict:
    return {"type": "FeatureCollection", "features": features}


def _coords(geometry: list[dict]) -> list[tuple[float, float]]:
    return [(round(p["lon"], 6), round(p["lat"], 6)) for p in geometry if p]


def piste_class(tags: dict) -> str:
    difficulty = tags.get("piste:difficulty", "")
    if tags.get("piste:grooming") == "backcountry":
        return "skiroute"
    return DIFFICULTY_CLASS.get(difficulty, "unknown")


def _first(tags: dict, *keys: str) -> str | None:
    for k in keys:
        v = tags.get(k)
        if v:
            return v
    return None


def _piste_props(osm_id: str, tags: dict, inherited: dict | None = None) -> dict:
    merged = dict(inherited or {})
    merged.update({k: v for k, v in tags.items() if v})
    cls = piste_class(merged)
    return {
        "osm_id": osm_id,
        "name": _first(merged, "piste:name", "name"),
        "ref": _first(merged, "piste:ref", "ref"),
        "difficulty": merged.get("piste:difficulty"),
        "class": cls,
        "color": COLORS[cls],
        "dashed": cls == "skiroute",
    }


def _is_area(tags: dict, coords: list[tuple[float, float]]) -> bool:
    closed = len(coords) >= 4 and coords[0] == coords[-1]
    return closed and tags.get("area") == "yes"


def parse(data: dict, hut_max_distance_m: float = HUT_MAX_DISTANCE_M) -> ParsedArea:
    elements = data.get("elements", [])
    result = ParsedArea()

    # Route relations give names/refs to their member ways.
    inherited: dict[int, dict] = {}
    route_relations = []
    for e in elements:
        if e["type"] == "relation" and e.get("tags", {}).get("piste:type") == "downhill":
            tags = e["tags"]
            if tags.get("type") == "route":
                route_relations.append(e)
                rel_tags = {k: tags[k] for k in
                            ("piste:name", "name", "piste:ref", "ref",
                             "piste:difficulty", "piste:grooming") if k in tags}
                for m in e.get("members", []):
                    if m["type"] == "way":
                        inherited.setdefault(m["ref"], {}).update(
                            {k: v for k, v in rel_tags.items()
                             if k not in inherited.get(m["ref"], {})})

    emitted_ways: set[int] = set()
    lines_for_huts: list[list[tuple[float, float]]] = []

    for e in elements:
        tags = e.get("tags", {})
        if e["type"] == "way" and tags.get("piste:type") == "downhill":
            coords = _coords(e.get("geometry", []))
            if len(coords) < 2:
                continue
            props = _piste_props(f"way/{e['id']}", tags, inherited.get(e["id"]))
            if _is_area(tags, coords):
                geom = {"type": "Polygon", "coordinates": [coords]}
            else:
                geom = {"type": "LineString", "coordinates": coords}
            result.pistes.append({"type": "Feature", "properties": props, "geometry": geom})
            emitted_ways.add(e["id"])
            lines_for_huts.append(coords)

        elif e["type"] == "way" and "aerialway" in tags:
            coords = _coords(e.get("geometry", []))
            if len(coords) < 2:
                continue
            props = {
                "osm_id": f"way/{e['id']}",
                "name": tags.get("name"),
                "ref": tags.get("ref"),
                "type": tags["aerialway"],
                "occupancy": _int(tags.get("aerialway:occupancy")),
                "capacity": _int(tags.get("aerialway:capacity")),
                "duration_min": duration_min(tags.get("aerialway:duration")),
            }
            result.lifts.append({"type": "Feature", "properties": props,
                                 "geometry": {"type": "LineString", "coordinates": coords}})
            lines_for_huts.append(coords)

        elif (e["type"] == "relation" and tags.get("piste:type") == "downhill"
              and tags.get("type") == "multipolygon"):
            for m in e.get("members", []):
                if m.get("role") != "outer" or m["type"] != "way":
                    continue
                coords = _coords(m.get("geometry", []))
                if len(coords) >= 4 and coords[0] == coords[-1]:
                    props = _piste_props(f"relation/{e['id']}", tags)
                    result.pistes.append({"type": "Feature", "properties": props,
                                          "geometry": {"type": "Polygon",
                                                       "coordinates": [coords]}})

    # Member ways of a route relation that lack piste tags themselves.
    for rel in route_relations:
        for m in rel.get("members", []):
            if m["type"] != "way" or m["ref"] in emitted_ways:
                continue
            coords = _coords(m.get("geometry", []))
            if len(coords) < 2:
                continue
            props = _piste_props(f"way/{m['ref']}", {}, inherited.get(m["ref"]))
            result.pistes.append({"type": "Feature", "properties": props,
                                  "geometry": {"type": "LineString", "coordinates": coords}})
            emitted_ways.add(m["ref"])
            lines_for_huts.append(coords)

    result.huts = _huts(elements, lines_for_huts, hut_max_distance_m)
    return result


def duration_min(v: str | None) -> float | None:
    """aerialway:duration is minutes ("6"), or "mm:ss" / "hh:mm:ss"."""
    if not v:
        return None
    v = v.split(";")[0].strip().lower().replace("min", "").strip()
    try:
        if ":" in v:
            parts = [int(p) for p in v.split(":")]
            if len(parts) == 2:
                return round(parts[0] + parts[1] / 60, 2)
            if len(parts) == 3:
                return round(parts[0] * 60 + parts[1] + parts[2] / 60, 2)
            return None
        return float(v.replace(",", "."))
    except ValueError:
        return None


def _int(v: str | None) -> int | None:
    if not v:
        return None
    digits = "".join(ch for ch in v.split(";")[0] if ch.isdigit())
    return int(digits) if digits else None


def _hut_point(e: dict) -> tuple[float, float] | None:
    if e["type"] == "node":
        return (round(e["lon"], 6), round(e["lat"], 6))
    if e["type"] == "way" and e.get("geometry"):
        c = centroid(_coords(e["geometry"]))
        return (round(c[0], 6), round(c[1], 6))
    if e["type"] == "relation" and e.get("bounds"):
        b = e["bounds"]
        return (round((b["minlon"] + b["maxlon"]) / 2, 6),
                round((b["minlat"] + b["maxlat"]) / 2, 6))
    return None


def hut_name(tags: dict) -> str | None:
    """The name a hut is known by on the slope. OSM sometimes lists several
    names with ';' (e.g. "Schitreff;Sporthotel Flachauwinkl"): take the first.
    No name at all: None, and the hut is left out of the package."""
    for key in ("name", "name:de", "official_name", "alt_name"):
        raw = tags.get(key)
        if raw:
            name = " ".join(raw.split(";")[0].split())
            if name:
                return name
    return None


def _huts(elements: list[dict], lines: list[list[tuple[float, float]]],
          max_distance_m: float) -> list[dict]:
    # Rough bbox per line to skip far-away lines quickly (~0.003 deg ≈ 200-300 m).
    margin = 0.003
    boxes = [(min(x for x, _ in l) - margin, min(y for _, y in l) - margin,
              max(x for x, _ in l) + margin, max(y for _, y in l) + margin) for l in lines]
    huts = []
    seen: set[str] = set()
    for e in elements:
        tags = e.get("tags", {})
        is_hut = tags.get("tourism") == "alpine_hut" or tags.get("amenity") in (
            "restaurant", "bar", "cafe", "pub", "fast_food", "biergarten")
        if not is_hut:
            continue
        osm_id = f"{e['type']}/{e['id']}"
        name = hut_name(tags)
        if osm_id in seen or name is None:
            continue
        p = _hut_point(e)
        if p is None:
            continue
        near = None
        for line, (x0, y0, x1, y1) in zip(lines, boxes):
            if x0 <= p[0] <= x1 and y0 <= p[1] <= y1:
                d = point_line_distance_m(p, line)
                if near is None or d < near:
                    near = d
        if near is None or near > max_distance_m:
            continue
        seen.add(osm_id)
        huts.append({
            "type": "Feature",
            "properties": {
                "osm_id": osm_id,
                "name": name,
                "kind": tags.get("tourism") if tags.get("tourism") == "alpine_hut"
                else tags.get("amenity"),
                "distance_to_piste_m": round(near),
            },
            "geometry": {"type": "Point", "coordinates": list(p)},
        })
    return huts
