"""Build an offline map package for one ski area.

    python build_area.py --area snow-space-salzburg
    python build_area.py --area snow-space-salzburg --only osm     # just GeoJSON
    python build_area.py --area snow-space-salzburg --refresh      # ignore Overpass cache

Result in output/: <id>-v<version>.zip and areas.json. Serve that folder with
`python -m http.server 8000` to test the app against it.
"""
from __future__ import annotations

import argparse
import json
import shutil
import sys

from skibuild import overpass, package, pmtiles_tool
from skibuild.config import OUTPUT_DIR, ROOT, load_areas
from skibuild.geo import pad_bbox
from skibuild.osm_parse import parse


def build_osm(area, work_dir, use_cache: bool) -> tuple[tuple, dict]:
    print(f"[1/5] bbox uit OSM: {', '.join(area.osm_objects)}")
    raw_bbox = overpass.objects_bbox(area.osm_objects, use_cache=use_cache)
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


def build_tiles(work_dir, bbox) -> str:
    basemap_url = package.latest_protomaps_build()
    print(f"[3/5] basiskaart uitsnijden uit {basemap_url} (tot zoom {package.BASEMAP_MAXZOOM})")
    pmtiles_tool.extract(basemap_url, work_dir / "basemap.pmtiles", bbox,
                         maxzoom=package.BASEMAP_MAXZOOM)
    print(f"[4/5] reliëf uitsnijden uit Mapterhorn (tot zoom {package.TERRAIN_MAXZOOM})")
    pmtiles_tool.extract(package.MAPTERHORN_PLANET, work_dir / "terrain.pmtiles", bbox,
                         maxzoom=package.TERRAIN_MAXZOOM)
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
    args = ap.parse_args(argv)

    area = areas[args.area]
    work_dir = OUTPUT_DIR / f"{area.id}-v{area.version}"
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
