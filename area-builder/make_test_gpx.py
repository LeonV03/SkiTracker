"""Make fake ski days as GPX along real lifts and pistes from a built package.

    python make_test_gpx.py --area snow-space-salzburg

Writes to ../testdata/:
  flachau-testdag.gpx             a full morning: lifts, runs, queue, photo stop, hut lunch
  flachau-testdag.expected.json   what really happened (for the analysis unit tests)
  gps-uitschieters.gpx            the same day with bad points (300 m jump, 140 km/h spike)
  gps-uitschieters.expected.json  where the bad points are
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import sys
from pathlib import Path

from skibuild.config import OUTPUT_DIR, ROOT, load_areas
from skibuild.elevation import TerrainSampler
from skibuild.skiday import SkiNetwork, add_noise, simulate_day, to_gpx

TESTDATA = ROOT.parent / "testdata"
VIENNA = dt.timezone(dt.timedelta(hours=1))  # CET in January


def inject_outliers(points: list[dict], truth: list) -> tuple[list[dict], list[dict]]:
    """Return a copy with known bad points plus a description of each.

    `truth` are the noise-free simulator points (same length), used to put every
    outlier in the middle of a real descent.
    """
    pts = [dict(p) for p in points]
    notes = []

    def run_index(start: int, span: int) -> int:
        # First index after `start` where the next `span` points are all on a run at > 8 m/s.
        for i in range(start, len(truth) - span):
            if all(truth[k].state == "run" and truth[k].speed > 8 for k in range(i, i + span)):
                return i
        raise RuntimeError("geen afdaling gevonden voor een uitschieter")

    m_per_deg_lon = lambda lat: 111_320 * math.cos(math.radians(lat))

    # 1. Single point that jumps 300 m north-east, then back.
    i = run_index(len(pts) // 4, 3)
    pts[i]["lat"] += 212 / 111_320
    pts[i]["lon"] += 212 / m_per_deg_lon(pts[i]["lat"])
    pts[i]["hdop"] = 4.8
    notes.append({"kind": "jump_300m", "time": pts[i]["t"], "index": i})

    # 2. Three points pushed ahead along the direction of travel: implied ~140 km/h.
    j = run_index(len(pts) // 2, 6)
    a, b = truth[j], truth[j + 1]
    dx = (b.lon - a.lon) * m_per_deg_lon(a.lat)
    dy = (b.lat - a.lat) * 111_320
    norm = math.hypot(dx, dy) or 1.0
    for k in (1, 2, 3):
        pts[j + k]["lat"] = pts[j]["lat"] + (dy / norm) * 39.0 * k / 111_320
        pts[j + k]["lon"] = pts[j]["lon"] + (dx / norm) * 39.0 * k / m_per_deg_lon(a.lat)
    notes.append({"kind": "speed_spike_140kmh", "time": pts[j + 1]["t"], "index": j + 1,
                  "points": 3})

    # 3. Twenty seconds of poor accuracy (hdop 8 ≈ 40 m) with extra scatter.
    m = run_index(3 * len(pts) // 4, 20)
    for k in range(20):
        p = pts[m + k]
        p["hdop"] = 8.0
        p["lat"] += ((-1) ** k) * 25 / 111_320
    notes.append({"kind": "poor_accuracy", "time": pts[m]["t"], "index": m, "points": 20})

    for n in notes:
        n["time"] = n["time"].astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    return pts, notes


def main(argv: list[str] | None = None) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    areas = load_areas()
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawTextHelpFormatter)
    ap.add_argument("--area", default="snow-space-salzburg", choices=sorted(areas))
    ap.add_argument("--start-lift", default="starjet 1")
    ap.add_argument("--date", default="2027-01-15")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--runs", type=int, default=12)
    args = ap.parse_args(argv)

    area = areas[args.area]
    pkg = OUTPUT_DIR / f"{area.id}-v{area.version}"
    if not (pkg / "terrain.pmtiles").exists():
        print(f"Pakket ontbreekt: draai eerst build_area.py --area {area.id}")
        return 1

    load = lambda n: json.loads((pkg / f"{n}.geojson").read_text(encoding="utf-8"))
    terrain = TerrainSampler(pkg / "terrain.pmtiles")
    net = SkiNetwork(load("pistes"), load("lifts"), load("huts"), terrain.elevation)

    start = dt.datetime.fromisoformat(f"{args.date}T09:15:00").replace(tzinfo=VIENNA)
    sim = simulate_day(net, args.start_lift, start, runs=args.runs, seed=args.seed)
    noisy = add_noise(sim.points, args.seed)

    TESTDATA.mkdir(exist_ok=True)
    # The app's analysis tests need the same lifts, pistes and huts (© OpenStreetMap, ODbL).
    geo_dir = TESTDATA / area.id
    geo_dir.mkdir(exist_ok=True)
    for name in ("lifts", "pistes", "huts"):
        (geo_dir / f"{name}.geojson").write_bytes((pkg / f"{name}.geojson").read_bytes())
    (geo_dir / "BRON.txt").write_text(
        "Pistes, liften en hutten: © OpenStreetMap-bijdragers, ODbL 1.0 "
        "(https://www.openstreetmap.org/copyright).\n"
        f"Gekopieerd uit het kaartpakket {pkg.name} door make_test_gpx.py.\n", encoding="utf-8")
    segments = [s.as_json() for s in sim.segments]
    runs = [s for s in segments if s["type"] == "run"]
    lifts = [s for s in segments if s["type"] == "lift"]
    summary = {
        "runs": len(runs),
        "lift_rides": len(lifts),
        "hut_visits": sum(1 for s in segments if s["type"] == "hut"),
        "pauses": sum(1 for s in segments if s["type"] == "pause"),
        "top_speed_kmh": round(max(r["top_speed_kmh"] for r in runs), 1),
        "ski_distance_m": round(sum(r["distance_m"] for r in runs)),
        "vertical_down_m": round(sum(r["vertical_m"] for r in runs)),
        "vertical_up_lift_m": round(sum(l["vertical_m"] for l in lifts)),
    }
    expected = {
        "description": "Nep-skidag in Snow Space Salzburg, gemaakt door make_test_gpx.py. "
                       "Waarden zonder GPS-ruis; topsnelheid = hoogste snelheid die 3 s is "
                       "volgehouden. Een hutbezoek splitst een afdaling in twee runs.",
        "area": area.id, "seed": args.seed, "points": len(noisy),
        "start": segments[0]["start"], "end": segments[-1]["end"],
        "summary": summary, "segments": segments,
    }

    gpx_path = TESTDATA / "flachau-testdag.gpx"
    gpx_path.write_text(to_gpx(noisy, "Flachau testdag"), encoding="utf-8")
    (TESTDATA / "flachau-testdag.expected.json").write_text(
        json.dumps(expected, ensure_ascii=False, indent=2), encoding="utf-8")

    bad, notes = inject_outliers(noisy, sim.points)
    (TESTDATA / "gps-uitschieters.gpx").write_text(
        to_gpx(bad, "Flachau testdag met uitschieters"), encoding="utf-8")
    (TESTDATA / "gps-uitschieters.expected.json").write_text(json.dumps({
        "description": "Zelfde dag als flachau-testdag.gpx, met bewust foute punten. De "
                       "analyse moet deze negeren en dezelfde runs en topsnelheid vinden.",
        "same_as": "flachau-testdag.expected.json", "outliers": notes,
    }, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"{gpx_path.name}: {len(noisy)} punten, {expected['start']} – {expected['end']}")
    for s in segments:
        label = s.get("name") or ", ".join(s.get("pistes", [])) or ""
        extra = (f"{s['distance_m']} m, -{s['vertical_m']} m, top {s['top_speed_kmh']} km/u"
                 if s["type"] == "run" else
                 f"+{s['vertical_m']} m" if s["type"] == "lift" else "")
        print(f"  {s['start'][11:19]}  {s['type']:<6} {s['duration_s']:>5} s  {label[:40]:<40} {extra}")
    print("Samenvatting:", json.dumps(summary, ensure_ascii=False))
    terrain.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
