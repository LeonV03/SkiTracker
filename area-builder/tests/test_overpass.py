import json

from skibuild import overpass
from skibuild.config import load_areas


def test_features_query_uses_lat_lon_order():
    q = overpass.features_query((13.1, 47.2, 13.5, 47.4))
    assert "[bbox:47.2,13.1,47.4,13.5]" in q
    assert 'way["piste:type"="downhill"]' in q
    assert "out geom;" in q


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
