"""Simulate a realistic ski day on real lifts and pistes, with ground truth.

The simulation is deterministic for a given seed. It produces 1 Hz points
(noise-free and noisy) plus a list of the segments that really happened, so
the app's analysis can be tested against known answers.
"""
from __future__ import annotations

import datetime as dt
import heapq
import math
import random
from dataclasses import dataclass, field

from .geo import haversine_m, line_length_m, point_line_distance_m

Coord = tuple[float, float]

LIFT_SPEED_MS = {
    "cable_car": 8.0, "gondola": 5.5, "mixed_lift": 5.5, "chair_lift": 4.8,
    "t-bar": 3.0, "j-bar": 3.0, "platter": 3.0, "drag_lift": 3.0,
    "rope_tow": 2.0, "magic_carpet": 0.8,
}
BIG_LIFTS = {"cable_car", "gondola", "mixed_lift", "chair_lift"}

CONNECT_M = 120.0      # walk/skate between lift stations and pistes
GAP_M = 35.0           # bridge small gaps between piste ways
MAX_UPHILL_M = 12.0    # allowed climb on a piste edge (DEM noise, flat traverses)


@dataclass
class Lift:
    osm_id: str
    name: str
    type: str
    coords: list[Coord]
    duration_min: int | None

    @property
    def bottom(self) -> Coord:
        return self.coords[0]

    @property
    def top(self) -> Coord:
        return self.coords[-1]


@dataclass
class Edge:
    to: Coord
    length: float
    piste: str | None
    piste_class: str


@dataclass
class Point:
    t: dt.datetime
    lon: float
    lat: float
    ele: float
    speed: float          # true speed m/s
    state: str            # lift, run, queue, hut, pause, walk


@dataclass
class Segment:
    type: str             # lift, run, queue, hut, pause
    start: dt.datetime
    end: dt.datetime
    name: str | None = None
    pistes: list[str] = field(default_factory=list)
    distance_m: float = 0.0
    vertical_m: float = 0.0
    top_speed_kmh: float = 0.0
    lift_type: str | None = None
    osm_id: str | None = None

    def as_json(self) -> dict:
        d = {"type": self.type, "start": _iso(self.start), "end": _iso(self.end),
             "duration_s": int((self.end - self.start).total_seconds())}
        if self.name:
            d["name"] = self.name
        if self.osm_id:
            d["osm_id"] = self.osm_id
        if self.type == "lift":
            d["lift_type"] = self.lift_type
            d["vertical_m"] = round(self.vertical_m)
        if self.type == "run":
            d["pistes"] = self.pistes
            d["distance_m"] = round(self.distance_m)
            d["vertical_m"] = round(self.vertical_m)
            d["top_speed_kmh"] = round(self.top_speed_kmh, 1)
        return d


def _iso(t: dt.datetime) -> str:
    return t.astimezone(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def _key(c) -> Coord:
    return (round(c[0], 6), round(c[1], 6))


class SkiNetwork:
    """Directed piste graph plus lifts."""

    def __init__(self, pistes_fc: dict, lifts_fc: dict, huts_fc: dict, elevation):
        self.elev_fn = elevation
        self._elev: dict[Coord, float] = {}
        self.graph: dict[Coord, list[Edge]] = {}
        self.lifts: list[Lift] = []
        self.huts = [(f["properties"].get("name"), tuple(f["geometry"]["coordinates"]))
                     for f in huts_fc["features"] if f["properties"].get("name")]

        for f in lifts_fc["features"]:
            p = f["properties"]
            coords = [_key(c) for c in f["geometry"]["coordinates"]]
            if self.ele(coords[0]) > self.ele(coords[-1]):
                coords.reverse()
            self.lifts.append(Lift(p["osm_id"], p.get("name") or p["type"], p["type"],
                                   coords, p.get("duration_min")))

        for f in pistes_fc["features"]:
            if f["geometry"]["type"] != "LineString":
                continue
            p = f["properties"]
            coords = [_key(c) for c in f["geometry"]["coordinates"]]
            # OSM draws pistes downhill; fix the odd way drawn the other way round.
            if self.ele(coords[0]) + 20 < self.ele(coords[-1]):
                coords.reverse()
            name = p.get("name") or p.get("ref")
            for a, b in zip(coords, coords[1:]):
                if self.ele(b) - self.ele(a) <= MAX_UPHILL_M:
                    self._add(a, b, name, p["class"])
        self._bridge_gaps()

    def ele(self, c: Coord) -> float:
        if c not in self._elev:
            self._elev[c] = self.elev_fn(c[0], c[1])
        return self._elev[c]

    def _add(self, a: Coord, b: Coord, name, cls) -> None:
        self.graph.setdefault(a, []).append(Edge(b, haversine_m(*a, *b), name, cls))
        self.graph.setdefault(b, [])

    def _bridge_gaps(self) -> None:
        nodes = list(self.graph)
        ends = [n for n in nodes if not self.graph[n]]  # dead ends
        for e in ends:
            best, best_d = None, GAP_M
            for n in nodes:
                if n == e or not self.graph[n]:
                    continue
                d = haversine_m(*e, *n)
                if d < best_d and self.ele(n) - self.ele(e) <= MAX_UPHILL_M:
                    best, best_d = n, d
            if best:
                self.graph[e].append(Edge(best, best_d, None, "connector"))

    def nodes_near(self, c: Coord, radius: float) -> list[tuple[Coord, float]]:
        return [(n, d) for n in self.graph if (d := haversine_m(*c, *n)) <= radius]

    def route_down(self, start: Coord, rng: random.Random, avoid: set[str] = frozenset()
                   ) -> list[tuple[Lift, list[Coord], list[Edge]]]:
        """All lifts reachable downhill from `start`, with the path to each bottom."""
        weights: dict[str, float] = {}

        def w(edge: Edge) -> float:
            k = edge.piste or edge.piste_class
            if k not in weights:
                weights[k] = rng.uniform(0.7, 1.4) * (1.8 if edge.piste_class == "skiroute" else 1.0)
            return edge.length * weights[k]

        dist: dict[Coord, float] = {}
        prev: dict[Coord, tuple[Coord, Edge | None]] = {}
        heap = []
        for n, d in self.nodes_near(start, CONNECT_M):
            dist[n] = d
            prev[n] = (start, None)
            heapq.heappush(heap, (d, n))
        while heap:
            d, n = heapq.heappop(heap)
            if d > dist.get(n, math.inf):
                continue
            for e in self.graph.get(n, []):
                nd = d + w(e)
                if nd < dist.get(e.to, math.inf):
                    dist[e.to] = nd
                    prev[e.to] = (n, e)
                    heapq.heappush(heap, (nd, e.to))

        results = []
        for lift in self.lifts:
            if lift.osm_id in avoid or lift.type not in BIG_LIFTS:
                continue
            near = [(n, haversine_m(*lift.bottom, *n)) for n in dist]
            near = [(n, d) for n, d in near if d <= CONNECT_M]
            if not near:
                continue
            target = min(near, key=lambda nd: dist[nd[0]] + nd[1])[0]
            path, edges, cur = [target], [], target
            while cur != start:
                p, e = prev[cur]
                if e:
                    edges.append(e)
                path.append(p)
                cur = p
            path.reverse()
            edges.reverse()
            path.append(lift.bottom)
            results.append((lift, path, edges))
        return results


class DaySimulator:
    def __init__(self, net: SkiNetwork, seed: int, start: dt.datetime):
        self.net = net
        self.rng = random.Random(seed)
        self.t = start
        self.points: list[Point] = []
        self.segments: list[Segment] = []

    # -- primitives -----------------------------------------------------------------
    def _emit(self, c: Coord, speed: float, state: str) -> None:
        self.points.append(Point(self.t, c[0], c[1], self.net.elev_fn(*c), speed, state))
        self.t += dt.timedelta(seconds=1)

    def _move(self, path: list[Coord], speed_fn, state: str) -> tuple[float, float]:
        """Move along a polyline at 1 Hz. Returns (distance, top speed sustained 3 s)."""
        speeds: list[float] = []
        v = 0.0 if state == "run" else speed_fn(0.0)
        travelled = 0.0
        seg_i, seg_pos = 0, 0.0
        lens = [haversine_m(*a, *b) for a, b in zip(path, path[1:])]
        total = sum(lens)
        pos = path[0]
        while travelled < total:
            slope = self._slope(path, seg_i)
            target = speed_fn(slope)
            if state == "run":
                v += max(-2.5, min(1.5, target - v))  # m/s² limits
                v = max(v, 1.5)
            else:
                v = target
            step = v
            travelled += step
            seg_pos += step
            while seg_i < len(lens) and seg_pos >= lens[seg_i]:
                seg_pos -= lens[seg_i]
                seg_i += 1
            if seg_i >= len(lens):
                pos = path[-1]
            else:
                a, b = path[seg_i], path[seg_i + 1]
                f = seg_pos / lens[seg_i] if lens[seg_i] else 0
                pos = (a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f)
            self._emit(pos, v, state)
            speeds.append(v)
        sustained = max((min(speeds[i:i + 3]) for i in range(len(speeds) - 2)), default=0.0)
        return total, sustained

    def _slope(self, path: list[Coord], i: int) -> float:
        i = min(i, len(path) - 2)
        a, b = path[i], path[i + 1]
        d = haversine_m(*a, *b)
        if d < 1:
            return 0.0
        return (self.net.ele(_key(a)) - self.net.ele(_key(b))) / d

    def _stand(self, c: Coord, seconds: int, state: str) -> None:
        for _ in range(seconds):
            jitter = (c[0] + self.rng.gauss(0, 0.00002), c[1] + self.rng.gauss(0, 0.00001))
            self._emit(jitter, 0.0, state)

    # -- day building blocks --------------------------------------------------------------
    def queue(self, lift: Lift) -> None:
        start = self.t
        self._stand(lift.bottom, self.rng.randint(60, 200), "queue")
        self.segments.append(Segment("queue", start, self.t, lift.name))

    def ride(self, lift: Lift) -> None:
        start = self.t
        length = sum(haversine_m(*a, *b) for a, b in zip(lift.coords, lift.coords[1:]))
        self._move(lift.coords, lambda _s: lift_speed(lift, length), "lift")
        vertical = self.net.ele(lift.top) - self.net.ele(lift.bottom)
        self.segments.append(Segment("lift", start, self.t, lift.name, vertical_m=vertical,
                                     lift_type=lift.type, osm_id=lift.osm_id))
        self._stand(lift.top, self.rng.randint(15, 45), "walk")

    def ski(self, path: list[Coord], edges: list[Edge], hut: tuple[str, Coord] | None,
            fast: bool) -> None:
        start = self.t
        factor = self.rng.uniform(0.9, 1.05)
        cap = 20.5 if fast else 15.5  # m/s: ~74 km/h on the fast run, ~56 km/h otherwise
        rng = self.rng
        wobble = [1.0]

        def speed(slope: float) -> float:
            # Turns make the along-track speed vary; a slow random walk around 1.0.
            wobble[0] = min(1.15, max(0.75, wobble[0] + rng.gauss(0, 0.04)))
            base = 3.5 + 30 * max(slope, 0) * (1.35 if fast else 1.0)
            return max(3.0, min(base * factor * wobble[0], cap))

        if hut:
            # Ski to the point nearest the hut, stop for lunch, then continue.
            hi = min(range(len(path)), key=lambda i: haversine_m(*path[i], *hut[1]))
            first, rest = path[:hi + 1], path[hi:]
        else:
            first, rest = path, []

        d1, top1 = self._move(first, speed, "run")
        top = top1
        dist = d1
        if hut:
            self._end_run(start, first, edges, dist, top)
            hs = self.t
            self._move([first[-1], hut[1]], lambda _s: 1.2, "walk")
            self._stand(hut[1], self.rng.randint(35 * 60, 55 * 60), "hut")
            self._move([hut[1], rest[0]], lambda _s: 1.2, "walk")
            self.segments.append(Segment("hut", hs, self.t, hut[0]))
            start = self.t
            d2, top2 = self._move(rest, speed, "run")
            self._end_run(start, rest, edges, d2, top2)
            return
        self._end_run(start, path, edges, dist, top)

    def _end_run(self, start, path, edges, dist, top) -> None:
        names = []
        for e in edges:
            if e.piste and (not names or names[-1] != e.piste):
                names.append(e.piste)
        vertical = self.net.ele(_key(path[0])) - self.net.ele(_key(path[-1]))
        self.segments.append(Segment("run", start, self.t, pistes=names, distance_m=dist,
                                     vertical_m=max(vertical, 0), top_speed_kmh=top * 3.6))

    def pause(self, c: Coord, seconds: int) -> None:
        start = self.t
        self._stand(c, seconds, "pause")
        self.segments.append(Segment("pause", start, self.t))


def find_lift(net: SkiNetwork, name: str) -> Lift:
    for lift in net.lifts:
        if lift.name.lower() == name.lower():
            return lift
    raise KeyError(f"lift '{name}' niet gevonden")


def simulate_day(net: SkiNetwork, start_lift: str, start: dt.datetime, runs: int = 9,
                 seed: int = 7, hut_after_run: int = 7, fast_run: int = 5) -> DaySimulator:
    sim = DaySimulator(net, seed, start)
    lift = find_lift(net, start_lift)
    visited: list[str] = []
    for i in range(1, runs + 1):
        sim.queue(lift)
        sim.ride(lift)
        visited.append(lift.osm_id)
        # Lift sections (Rote 8er I -> II): the next lift starts at this top station.
        while (section := next_section(net, lift)) is not None:
            lift = section
            sim.ride(lift)
            visited.append(lift.osm_id)
        long_enough = lambda o: line_length_m(o[1]) >= MIN_RUN_M
        options = [o for o in net.route_down(lift.top, sim.rng, avoid={lift.osm_id})
                   if long_enough(o)]
        if not options:
            options = [o for o in net.route_down(lift.top, sim.rng) if long_enough(o)]
        if not options:
            raise RuntimeError(f"geen afdaling gevonden vanaf {lift.name}")
        # Prefer lifts not yet ridden, then longer descents.
        options.sort(key=lambda o: (o[0].osm_id in visited, -line_length_m(o[1])))
        hut = None
        if i >= hut_after_run and not any(s.type == "hut" for s in sim.segments):
            # Lunch on the first descent from here that passes a hut.
            with_hut = [(o, h) for o in options if (h := nearest_hut(net, o[1]))]
            if with_hut:
                (nxt, path, edges), hut = sim.rng.choice(with_hut[:3])
        if hut is None:
            nxt, path, edges = sim.rng.choice(options[:3])
        if i == 2:
            sim.pause(path[0], sim.rng.randint(150, 240))  # photo stop at the top
        sim.ski(path, edges, hut, fast=(i == fast_run))
        lift = nxt
    return sim


def lift_speed(lift: Lift, length_m: float) -> float:
    """Speed from the OSM duration when plausible, else a typical speed for the type."""
    default = LIFT_SPEED_MS.get(lift.type, 4.0)
    if lift.duration_min:
        v = length_m / (lift.duration_min * 60)
        if 0.5 * default <= v <= 1.6 * default:
            return v
    return default


SECTION_M = 80.0
MIN_RUN_M = 400.0


def next_section(net: SkiNetwork, lift: Lift) -> Lift | None:
    """A big lift whose bottom station is at this lift's top station, going higher."""
    for other in net.lifts:
        if (other.osm_id != lift.osm_id and other.type in BIG_LIFTS
                and haversine_m(*lift.top, *other.bottom) <= SECTION_M
                and net.ele(other.top) > net.ele(lift.top) + 50):
            return other
    return None


def nearest_hut(net: SkiNetwork, path: list[Coord]) -> tuple[str, Coord] | None:
    best, best_d = None, 80.0
    for name, c in net.huts:
        d = point_line_distance_m(c, path)
        if d < best_d:
            best, best_d = (name, c), d
    return best


# -- noise and output ------------------------------------------------------------------------

def add_noise(points: list[Point], seed: int, sigma_m: float = 2.5) -> list[dict]:
    """GPS-like noise: correlated horizontal error, barometer-free elevation noise, hdop."""
    rng = random.Random(seed + 1000)
    ex = ey = ez = 0.0
    out = []
    for p in points:
        ex = 0.9 * ex + rng.gauss(0, sigma_m * 0.44)
        ey = 0.9 * ey + rng.gauss(0, sigma_m * 0.44)
        ez = 0.95 * ez + rng.gauss(0, 1.2)
        dlat = ey / 111_320
        dlon = ex / (111_320 * math.cos(math.radians(p.lat)))
        out.append({"t": p.t, "lat": p.lat + dlat, "lon": p.lon + dlon, "ele": p.ele + ez,
                    "hdop": round(rng.uniform(0.6, 1.3), 1)})
    return out


def to_gpx(points: list[dict], name: str) -> str:
    rows = []
    for p in points:
        rows.append(
            f'<trkpt lat="{p["lat"]:.7f}" lon="{p["lon"]:.7f}"><ele>{p["ele"]:.1f}</ele>'
            f'<time>{_iso(p["t"])}</time><hdop>{p["hdop"]}</hdop></trkpt>')
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<gpx version="1.1" creator="SkiTracker area-builder" '
        'xmlns="http://www.topografix.com/GPX/1/1">\n'
        f"<metadata><name>{name}</name></metadata>\n"
        f"<trk><name>{name}</name><trkseg>\n" + "\n".join(rows) + "\n</trkseg></trk>\n</gpx>\n"
    )
