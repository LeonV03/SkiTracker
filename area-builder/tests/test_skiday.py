import datetime as dt
import json
import math
import re
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

from skibuild.skiday import (Lift, SkiNetwork, add_noise, lift_speed, next_section,
                             simulate_day, to_gpx)

TESTDATA = Path(__file__).resolve().parents[2] / "testdata"
START = dt.datetime(2027, 1, 15, 9, 0, tzinfo=dt.timezone.utc)


def fc(features):
    return {"type": "FeatureCollection", "features": features}


def line(props, coords):
    return {"type": "Feature", "properties": props,
            "geometry": {"type": "LineString", "coordinates": coords}}


def elevation(lon, lat):
    """A simple slope: 1000 m in the valley (lat 47.000), 1500 m at the top (47.020)."""
    return 1000 + (lat - 47.0) * 25_000


# Two lifts from the valley (47.000) to the top (47.020), with a piste back down
# on each side, plus a hut half-way down piste A.
LIFTS = fc([
    line({"osm_id": "way/1", "name": "Lift A", "type": "chair_lift", "duration_min": None},
         [[13.000, 47.000], [13.000, 47.020]]),
    line({"osm_id": "way/2", "name": "Lift B", "type": "gondola", "duration_min": 4},
         [[13.010, 47.000], [13.010, 47.020]]),
])
PISTES = fc([
    # Drawn downhill from top of A to bottom of B, and from top of B to bottom of A.
    line({"name": "Piste A", "ref": "1", "class": "blue"},
         [[13.0005, 47.020], [13.004, 47.015], [13.008, 47.008], [13.0095, 47.0005]]),
    line({"name": "Piste B", "ref": "2", "class": "red"},
         [[13.0095, 47.020], [13.006, 47.012], [13.002, 47.006], [13.0005, 47.0005]]),
])
HUTS = fc([{"type": "Feature", "properties": {"name": "Testalm"},
            "geometry": {"type": "Point", "coordinates": [13.0062, 47.0118]}}])


@pytest.fixture
def net():
    return SkiNetwork(PISTES, LIFTS, HUTS, elevation)


def test_lifts_point_uphill(net):
    for lift in net.lifts:
        assert net.ele(lift.top) > net.ele(lift.bottom)


def test_route_down_finds_other_lift(net):
    import random
    a = next(l for l in net.lifts if l.name == "Lift A")
    options = net.route_down(a.top, random.Random(1), avoid={a.osm_id})
    names = [o[0].name for o in options]
    assert names == ["Lift B"]
    lift, path, edges = options[0]
    assert {e.piste for e in edges if e.piste} == {"Piste A"}
    assert path[-1] == lift.bottom


def test_lift_speed_uses_plausible_duration_only():
    gondola = Lift("w", "G", "gondola", [(0, 0), (0, 0.01)], 4)
    assert lift_speed(gondola, 1200) == pytest.approx(5.0)       # 1200 m / 240 s
    wrong = Lift("w", "G", "gondola", [(0, 0), (0, 0.01)], 280)  # "04:40" read as 440 min
    assert lift_speed(wrong, 1200) == 5.5                        # falls back to default


def test_next_section(net):
    a = next(l for l in net.lifts if l.name == "Lift A")
    assert next_section(net, a) is None
    upper = Lift("way/9", "Lift A II", "chair_lift", [a.top, (13.0, 47.03)], None)
    net.lifts.append(upper)
    assert next_section(net, a) is upper


def test_simulated_day_has_consistent_truth(net):
    sim = simulate_day(net, "Lift A", START, runs=4, seed=3, hut_after_run=2, fast_run=3)
    types = [s.type for s in sim.segments]
    assert types.count("lift") == 4
    assert "hut" in types
    # Points are 1 Hz and gapless.
    times = [p.t for p in sim.points]
    assert all((b - a).total_seconds() == 1 for a, b in zip(times, times[1:]))
    # Segments follow each other in time.
    for a, b in zip(sim.segments, sim.segments[1:]):
        assert a.end <= b.start
    for s in sim.segments:
        if s.type == "run":
            assert 0 < s.top_speed_kmh < 80
            assert s.vertical_m > 0
            avg = s.distance_m / (s.end - s.start).total_seconds() * 3.6
            assert 15 < avg < 55, avg


def test_noise_is_deterministic_and_small(net):
    sim = simulate_day(net, "Lift A", START, runs=2, seed=5, hut_after_run=99)
    n1 = add_noise(sim.points, 5)
    n2 = add_noise(sim.points, 5)
    assert n1 == n2
    errs = [math.hypot((n["lat"] - p.lat) * 111_320,
                       (n["lon"] - p.lon) * 111_320 * math.cos(math.radians(p.lat)))
            for n, p in zip(n1, sim.points)]
    assert max(errs) < 20


def test_gpx_is_valid_xml(net):
    sim = simulate_day(net, "Lift A", START, runs=1, seed=5, hut_after_run=99)
    root = ET.fromstring(to_gpx(add_noise(sim.points, 5), "Test"))
    ns = {"g": "http://www.topografix.com/GPX/1/1"}
    pts = root.findall(".//g:trkpt", ns)
    assert len(pts) == len(sim.points)
    assert pts[0].find("g:time", ns).text == "2027-01-15T09:00:00Z"


# -- the committed test files ----------------------------------------------------------

@pytest.mark.skipif(not (TESTDATA / "flachau-testdag.gpx").exists(), reason="testdata ontbreekt")
def test_committed_testdag_matches_expected():
    expected = json.loads((TESTDATA / "flachau-testdag.expected.json").read_text(encoding="utf-8"))
    gpx = (TESTDATA / "flachau-testdag.gpx").read_text(encoding="utf-8")
    times = re.findall(r"<time>([^<]+)</time>", gpx)
    assert len(times) == expected["points"]
    assert times[0] == expected["start"]
    s = expected["summary"]
    assert s["hut_visits"] >= 1 and s["runs"] >= 8
    assert 40 < s["top_speed_kmh"] < 90


@pytest.mark.skipif(not (TESTDATA / "gps-uitschieters.gpx").exists(), reason="testdata ontbreekt")
def test_committed_outliers_are_inside_runs():
    expected = json.loads((TESTDATA / "flachau-testdag.expected.json").read_text(encoding="utf-8"))
    outliers = json.loads((TESTDATA / "gps-uitschieters.expected.json").read_text(encoding="utf-8"))
    kinds = {o["kind"] for o in outliers["outliers"]}
    assert kinds == {"jump_300m", "speed_spike_140kmh", "poor_accuracy"}
    for o in outliers["outliers"]:
        seg = [x for x in expected["segments"] if x["start"] <= o["time"] < x["end"]]
        assert seg and seg[0]["type"] == "run", o
