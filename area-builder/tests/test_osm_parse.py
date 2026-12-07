from skibuild.osm_parse import COLORS, parse, piste_class


def g(*pts):
    """Overpass geometry from (lon, lat) pairs."""
    return [{"lon": lon, "lat": lat} for lon, lat in pts]


# A tiny fake ski area around (13.30, 47.33).
SAMPLE = {
    "elements": [
        # Blue piste with its own name.
        {"type": "way", "id": 1,
         "tags": {"piste:type": "downhill", "piste:difficulty": "easy", "piste:name": "Sonnenpiste"},
         "geometry": g((13.300, 47.330), (13.302, 47.328), (13.304, 47.326))},
        # Unnamed red piste way that gets its name from a route relation.
        {"type": "way", "id": 2,
         "tags": {"piste:type": "downhill", "piste:difficulty": "intermediate"},
         "geometry": g((13.310, 47.330), (13.312, 47.326))},
        {"type": "relation", "id": 100,
         "tags": {"type": "route", "route": "piste", "piste:type": "downhill",
                  "piste:name": "Griessenkar", "piste:ref": "7", "piste:difficulty": "intermediate"},
         "members": [
             {"type": "way", "ref": 2, "role": "", "geometry": g((13.310, 47.330), (13.312, 47.326))},
             # Member without piste tags of its own: must still be emitted.
             {"type": "way", "ref": 3, "role": "", "geometry": g((13.312, 47.326), (13.313, 47.324))},
         ]},
        # Ski route (freeride) as an area polygon.
        {"type": "way", "id": 4,
         "tags": {"piste:type": "downhill", "piste:difficulty": "freeride", "area": "yes"},
         "geometry": g((13.320, 47.330), (13.321, 47.330), (13.321, 47.331), (13.320, 47.330))},
        # Nordic piste: not downhill, ignored by the query normally; check parser ignores it too.
        {"type": "way", "id": 5, "tags": {"piste:type": "nordic"},
         "geometry": g((13.33, 47.33), (13.34, 47.33))},
        # Chair lift.
        {"type": "way", "id": 10,
         "tags": {"aerialway": "chair_lift", "name": "Star Jet 1", "aerialway:occupancy": "6",
                  "aerialway:capacity": "3200", "aerialway:duration": "6"},
         "geometry": g((13.304, 47.326), (13.300, 47.330))},
        # Hut right next to the blue piste.
        {"type": "node", "id": 20, "lon": 13.3021, "lat": 47.3281,
         "tags": {"amenity": "restaurant", "name": "Almhütte"}},
        # Alpine hut as a building outline, near the lift top.
        {"type": "way", "id": 21, "tags": {"tourism": "alpine_hut", "name": "Bergstation Hütte"},
         "geometry": g((13.3000, 47.3301), (13.3002, 47.3301), (13.3002, 47.3303), (13.3000, 47.3301))},
        # Village pizzeria 2 km away: must be filtered out.
        {"type": "node", "id": 22, "lon": 13.33, "lat": 47.345,
         "tags": {"amenity": "restaurant", "name": "Pizzeria Dorf"}},
        # Supermarket: not a hut.
        {"type": "node", "id": 23, "lon": 13.3021, "lat": 47.3282, "tags": {"shop": "supermarket"}},
    ]
}


def test_piste_classes_and_colors():
    area = parse(SAMPLE)
    by_id = {f["properties"]["osm_id"]: f["properties"] for f in area.pistes}
    assert by_id["way/1"]["class"] == "blue"
    assert by_id["way/1"]["color"] == COLORS["blue"]
    assert by_id["way/2"]["class"] == "red"
    assert by_id["way/4"]["class"] == "skiroute"
    assert by_id["way/4"]["dashed"] is True


def test_route_relation_names_member_ways():
    area = parse(SAMPLE)
    by_id = {f["properties"]["osm_id"]: f["properties"] for f in area.pistes}
    assert by_id["way/2"]["name"] == "Griessenkar"
    assert by_id["way/2"]["ref"] == "7"
    # Way 3 has no tags of its own but belongs to the relation.
    assert by_id["way/3"]["name"] == "Griessenkar"
    assert by_id["way/3"]["class"] == "red"


def test_own_tags_win_over_relation():
    data = {"elements": [
        {"type": "way", "id": 1, "tags": {"piste:type": "downhill", "piste:name": "Eigen",
                                          "piste:difficulty": "easy"},
         "geometry": g((13.3, 47.3), (13.31, 47.29))},
        {"type": "relation", "id": 9,
         "tags": {"type": "route", "piste:type": "downhill", "piste:name": "Relatie",
                  "piste:difficulty": "advanced"},
         "members": [{"type": "way", "ref": 1, "role": "", "geometry": []}]},
    ]}
    props = parse(data).pistes[0]["properties"]
    assert props["name"] == "Eigen"
    assert props["class"] == "blue"


def test_area_piste_is_polygon_and_nordic_ignored():
    area = parse(SAMPLE)
    geoms = {f["properties"]["osm_id"]: f["geometry"]["type"] for f in area.pistes}
    assert geoms["way/4"] == "Polygon"
    assert geoms["way/1"] == "LineString"
    assert "way/5" not in geoms


def test_lifts():
    area = parse(SAMPLE)
    assert len(area.lifts) == 1
    lift = area.lifts[0]["properties"]
    assert lift["name"] == "Star Jet 1"
    assert lift["type"] == "chair_lift"
    assert lift["occupancy"] == 6
    assert lift["capacity"] == 3200
    assert lift["duration_min"] == 6


def test_huts_near_pistes_only():
    area = parse(SAMPLE)
    names = {f["properties"]["name"] for f in area.huts}
    assert names == {"Almhütte", "Bergstation Hütte"}
    alm = next(f for f in area.huts if f["properties"]["name"] == "Almhütte")
    assert alm["geometry"]["type"] == "Point"
    assert alm["properties"]["distance_to_piste_m"] < 20


def test_stats():
    stats = parse(SAMPLE).stats()
    assert stats["pistes_per_class"] == {"blue": 1, "red": 2, "skiroute": 1}
    assert stats["lifts"] == 1
    assert stats["huts"] == 2


def test_duration_formats():
    from skibuild.osm_parse import duration_min
    assert duration_min("6") == 6
    assert duration_min("04:40") == 4.67
    assert duration_min("00:04:40") == 4.67
    assert duration_min("7 min") == 7
    assert duration_min("2,5") == 2.5
    assert duration_min("fast") is None
    assert duration_min(None) is None


def test_piste_class_unknown_and_backcountry():
    assert piste_class({}) == "unknown"
    assert piste_class({"piste:difficulty": "easy", "piste:grooming": "backcountry"}) == "skiroute"
    assert piste_class({"piste:difficulty": "novice"}) == "blue"
    assert piste_class({"piste:difficulty": "expert"}) == "black"


def test_collections_are_geojson():
    fc = parse(SAMPLE).collections()
    assert set(fc) == {"pistes", "lifts", "huts"}
    for c in fc.values():
        assert c["type"] == "FeatureCollection"
        for f in c["features"]:
            assert f["type"] == "Feature"


def test_hut_names_as_known_on_the_slope():
    from skibuild.osm_parse import hut_name
    assert hut_name({"name": "Schitreff;Sporthotel Flachauwinkl"}) == "Schitreff"
    assert hut_name({"name": "  Gipfel   Stadl "}) == "Gipfel Stadl"
    assert hut_name({"name:de": "Almhütte"}) == "Almhütte"
    assert hut_name({"amenity": "restaurant"}) is None


def test_huts_without_name_are_left_out():
    data = {"elements": [dict(e) for e in SAMPLE["elements"]]}
    data["elements"].append({"type": "node", "id": 999, "lon": 13.3021, "lat": 47.3281,
                             "tags": {"amenity": "restaurant"}})
    area = parse(data)
    assert all(f["properties"]["name"] for f in area.huts)
