"""Build an offline map package for one ski area.

    python build_area.py --area snow-space-salzburg
    python build_area.py --area snow-space-salzburg --only osm     # just GeoJSON
    python build_area.py --area snow-space-salzburg --refresh      # ignore Overpass cache
    python build_area.py --area snow-space-salzburg --osm-from ../testdata/snow-space-salzburg
                                                                    # Overpass down: reuse GeoJSON

Result in output/: <id>-v<version>.zip and areas.json. Serve that folder with
`python -m http.server 8000` to test the app against it.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys
from collections import Counter
from pathlib import Path

from skibuild import overpass, package, pmtiles_tool, contours
from skibuild.config import OUTPUT_DIR, ROOT, load_areas
from skibuild.geo import pad_bbox
from skibuild.osm_parse import parse


def build_osm(area, work_dir, use_cache: bool) -> tuple[tuple, dict]:
    print(f"[1/5] bbox uit OSM: {', '.join(area.osm_objects)}")
    raw_bbox = overpass.objects_bbox(area.osm_objects, use_cache=use_cache)
    if area.osm_named:
        around = pad_bbox(raw_bbox, area.search_km)
        named, refs = overpass.named_areas(area.osm_named, around, use_cache=use_cache)
        print(f"      op naam ({', '.join(area.osm_named)}): {'; '.join(refs)}")
        raw_bbox = overpass.union_bbox(raw_bbox, named)
    bbox = pad_bbox(raw_bbox, area.padding_km)
    print(f"      bbox {bbox} (incl. {area.padding_km} km marge)")

    print("[2/5] pistes, liften en hutten ophalen via Overpass")
    data = overpass.fetch_features(bbox, use_cache=use_cache)
    parsed = parse(data)

    work_dir.mkdir(parents=True, exist_ok=True)
    for name, fc in parsed.collections().items():
        (work_dir / f"{name}.geojson").write_text(
            json.dumps(fc, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    return bbox, parsed.stats()


def osm_from_dir(area, source_dir, work_dir) -> tuple[tuple, dict]:
    """Reuse pistes/lifts/huts GeoJSON from an earlier build (e.g. testdata/) when Overpass is down."""
    print(f"[1-2/5] pistes, liften en hutten uit {source_dir} (geen Overpass)")
    work_dir.mkdir(parents=True, exist_ok=True)
    collections = {}
    for name in ("pistes", "lifts", "huts"):
        src = source_dir / f"{name}.geojson"
        collections[name] = json.loads(src.read_text(encoding="utf-8"))
        shutil.copy(src, work_dir / f"{name}.geojson")

    points: list[tuple[float, float]] = []

    def walk(c):
        if isinstance(c[0], (int, float)):
            points.append((c[0], c[1]))
        else:
            for x in c:
                walk(x)

    for fc in collections.values():
        for f in fc["features"]:
            walk(f["geometry"]["coordinates"])
    raw_bbox = (min(p[0] for p in points), min(p[1] for p in points),
                max(p[0] for p in points), max(p[1] for p in points))
    bbox = pad_bbox(raw_bbox, area.padding_km)
    print(f"      bbox {bbox} (incl. {area.padding_km} km marge)")

    pistes, lifts = collections["pistes"]["features"], collections["lifts"]["features"]
    stats = {
        "pistes": len(pistes),
        "pistes_per_class": dict(sorted(Counter(f["properties"]["class"] for f in pistes).items())),
        "lifts": len(lifts),
        "lift_types": dict(sorted(Counter(f["properties"]["type"] for f in lifts).items())),
        "huts": len(collections["huts"]["features"]),
    }
    return bbox, stats


def build_tiles(work_dir, bbox) -> str:
    basemap_url = package.latest_protomaps_build()
    print(f"[3/5] basiskaart uitsnijden uit {basemap_url} (tot zoom {package.BASEMAP_MAXZOOM})")
    pmtiles_tool.extract(basemap_url, work_dir / "basemap.pmtiles", bbox,
                         maxzoom=package.BASEMAP_MAXZOOM)
    print(f"[4/5] reliëf uitsnijden uit Mapterhorn (tot zoom {package.TERRAIN_MAXZOOM})")
    pmtiles_tool.extract(package.MAPTERHORN_PLANET, work_dir / "terrain.pmtiles", bbox,
                         maxzoom=package.TERRAIN_MAXZOOM)
    n = contours.write_contours(work_dir, bbox)
    print(f"      hoogtelijnen: {n} lijnen (elke {contours.INTERVAL_M} m)")
    return basemap_url


def print_stats(stats: dict) -> None:
    print("\nControle (vergelijk met de officiële pistekaart):")
    print(f"  pistes:  {stats['pistes']} stukken")
    for cls, n in stats["pistes_per_class"].items():
        print(f"           {cls:<9} {n}")
    print(f"  liften:  {stats['lifts']}")
    for t, n in stats["lift_types"].items():
        print(f"           {t:<12} {n}")
    print(f"  hutten:  {stats['huts']}")


def print_sizes(manifest: dict, zip_path) -> None:
    print("\nBestanden:")
    for f in manifest["files"]:
        if "/" not in f["path"]:
            print(f"  {f['path']:<18} {f['bytes'] / 1_000_000:7.2f} MB")
    fonts = sum(f["bytes"] for f in manifest["files"] if f["path"].startswith("fonts/"))
    print(f"  {'fonts/':<18} {fonts / 1_000_000:7.2f} MB")
    print(f"  {zip_path.name:<18} {zip_path.stat().st_size / 1_000_000:7.2f} MB (zip)")


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")  # Windows console: ü, ß, ë
    areas = load_areas()
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--area", required=True, choices=sorted(areas))
    ap.add_argument("--only", choices=["osm"], help="alleen deze stap uitvoeren")
    ap.add_argument("--refresh", action="store_true", help="Overpass-cache negeren")
    ap.add_argument("--osm-from", metavar="MAP",
                    help="pistes/liften/hutten-GeoJSON uit deze map gebruiken in plaats van Overpass")
    args = ap.parse_args(argv)

    area = areas[args.area]
    work_dir = OUTPUT_DIR / f"{area.id}-v{area.version}"
    if args.osm_from:
        bbox, stats = osm_from_dir(area, Path(args.osm_from), work_dir)
    else:
        bbox, stats = build_osm(area, work_dir, use_cache=not args.refresh)
    print_stats(stats)
    if args.only == "osm":
        return 0

    basemap_url = build_tiles(work_dir, bbox)
    print("[5/5] stijl, lettertypen, manifest en zip")
    package.fetch_glyphs(work_dir)
    package.write_style(work_dir, area.name, bbox)
    manifest = package.write_manifest(work_dir, area, bbox, stats, basemap_url)
    zip_path = package.make_zip(work_dir, OUTPUT_DIR / f"{area.id}-v{area.version}.zip")
    entry = package.update_areas_index(OUTPUT_DIR / "areas.json", area, bbox, zip_path)
    shutil.copy(ROOT / "preview.html", OUTPUT_DIR / "preview.html")
    print_sizes(manifest, zip_path)
    print(f"\nKlaar: {zip_path}\n       areas.json bijgewerkt ({entry['size_mb']} MB)")
    print("Bekijken: python serve.py  →  http://localhost:8000/preview.html")
    return 0


if __name__ == "__main__":
    sys.exit(main())
