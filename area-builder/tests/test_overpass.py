import json

from skibuild import overpass
from skibuild.config import load_areas


def test_features_queries_use_lat_lon_order():
    qs = overpass.features_queries((13.1, 47.2, 13.5, 47.4))
    assert set(qs) == {"pistes", "lifts", "huts"}
    for q in qs.values():
        assert "[bbox:47.2,13.1,47.4,13.5]" in q
        assert q.endswith("out geom;")
    assert 'way["piste:type"="downhill"]' in qs["pistes"]
    assert "aerialway" in qs["lifts"]
    assert "alpine_hut" in qs["huts"]


def test_fetch_features_merges_and_dedupes(tmp_path):
    import hashlib
    bbox = (13.1, 47.2, 13.5, 47.4)
    for name, q in overpass.features_queries(bbox).items():
        key = hashlib.sha256(q.encode()).hexdigest()[:16]
        els = [{"type": "way", "id": 1}] if name != "huts" else [
            {"type": "way", "id": 1}, {"type": "node", "id": 2}]
        (tmp_path / f"overpass-{key}.json").write_text(json.dumps({"elements": els}))
    merged = overpass.fetch_features(bbox, cache_dir=tmp_path)
    assert merged["elements"] == [{"type": "way", "id": 1}, {"type": "node", "id": 2}]


def test_run_uses_cache_without_network(tmp_path):
    query = "[out:json];node(1);out;"
    import hashlib
    key = hashlib.sha256(query.encode()).hexdigest()[:16]
    (tmp_path / f"overpass-{key}.json").write_text(json.dumps({"elements": [{"id": 1}]}))
    assert overpass.run(query, cache_dir=tmp_path) == {"elements": [{"id": 1}]}


def test_relation_bbox_from_cache(tmp_path):
    query = overpass.relation_bbox_query(42)
    import hashlib
    key = hashlib.sha256(query.encode()).hexdigest()[:16]
    (tmp_path / f"overpass-{key}.json").write_text(json.dumps({"elements": [
        {"type": "relation", "id": 42,
         "bounds": {"minlat": 47.1, "minlon": 13.1, "maxlat": 47.2, "maxlon": 13.3}}]}))
    assert overpass.relation_bbox(42, cache_dir=tmp_path) == (13.1, 47.1, 13.3, 47.2)


def test_areas_source_is_valid():
    areas = load_areas()
    ssz = areas["snow-space-salzburg"]
    assert ssz.osm_relation == 15072985
    assert ssz.version >= 1
    assert "Flachau" in ssz.places
