import json

import pytest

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


def _cache(tmp_path, query, elements):
    import hashlib
    key = hashlib.sha256(query.encode()).hexdigest()[:16]
    (tmp_path / f"overpass-{key}.json").write_text(json.dumps({"elements": elements}))


def test_objects_bbox_combines_relation_and_way(tmp_path):
    refs = ["relation/42", "way/7"]
    q = overpass.objects_bbox_query(refs)
    assert "relation(42);way(7);" in q
    _cache(tmp_path, q, [
        {"type": "relation", "id": 42,
         "bounds": {"minlat": 47.1, "minlon": 13.1, "maxlat": 47.2, "maxlon": 13.3}},
        {"type": "way", "id": 7,
         "bounds": {"minlat": 47.05, "minlon": 13.2, "maxlat": 47.15, "maxlon": 13.4}},
    ])
    assert overpass.objects_bbox(refs, cache_dir=tmp_path) == (13.1, 47.05, 13.4, 47.2)


def test_objects_bbox_missing_object_fails(tmp_path):
    refs = ["relation/42", "way/8"]
    _cache(tmp_path, overpass.objects_bbox_query(refs), [
        {"type": "relation", "id": 42,
         "bounds": {"minlat": 47.1, "minlon": 13.1, "maxlat": 47.2, "maxlon": 13.3}}])
    with pytest.raises(RuntimeError, match="way/8"):
        overpass.objects_bbox(refs, cache_dir=tmp_path)


def test_bad_osm_object_reference():
    from skibuild.config import parse_osm_object
    assert parse_osm_object("way/123") == ("way", 123)
    for bad in ("123", "street/1", "way/abc"):
        with pytest.raises(ValueError):
            parse_osm_object(bad)


def test_areas_source_is_valid():
    areas = load_areas()
    ssz = areas["snow-space-salzburg"]
    # Snow Space Salzburg plus the Shuttleberg Flachauwinkl-Kleinarl.
    assert ssz.osm_objects == ["relation/15072985", "way/341994406", "way/461926159"]
    assert ssz.version >= 1
    assert {"Flachau", "Kleinarl"} <= set(ssz.places)


def test_named_areas_query_searches_ski_areas_by_name():
    q = overpass.named_areas_query(["Zauchensee"], (13.2, 47.2, 13.6, 47.5))
    assert '["landuse"="winter_sports"]["name"~"Zauchensee",i](47.2,13.2,47.5,13.6)' in q
    assert q.endswith("out tags bb;")


def test_named_areas_bounds_and_missing_name(tmp_path):
    around = (13.2, 47.2, 13.6, 47.5)
    _cache(tmp_path, overpass.named_areas_query(["Zauchensee"], around), [
        {"type": "way", "id": 9, "tags": {"name": "Skigebiet Zauchensee"},
         "bounds": {"minlat": 47.26, "minlon": 13.42, "maxlat": 47.31, "maxlon": 13.50}},
    ])
    bbox, refs = overpass.named_areas(["Zauchensee"], around, cache_dir=tmp_path)
    assert bbox == (13.42, 47.26, 13.50, 47.31)
    assert refs == ["way/9 Skigebiet Zauchensee"]
    assert overpass.union_bbox((13.3, 47.25, 13.45, 47.4), bbox) == (13.3, 47.25, 13.50, 47.4)

    _cache(tmp_path, overpass.named_areas_query(["Nergens"], around), [])
    with pytest.raises(RuntimeError, match="Nergens"):
        overpass.named_areas(["Nergens"], around, cache_dir=tmp_path)


def test_real_area_includes_zauchensee():
    area = load_areas()["snow-space-salzburg"]
    assert "way/461926159" in area.osm_objects
    assert "Zauchensee" in area.places
