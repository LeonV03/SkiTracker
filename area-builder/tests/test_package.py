import datetime as dt
import json
import zipfile

from skibuild import package
from skibuild.config import AreaSource
from skibuild.style import AREA_DIR_TOKEN, build_style

AREA = AreaSource(id="test-area", name="Testgebied", region="Ski amadé",
                  places=["Flachau"], osm_objects=["relation/1"], padding_km=1.0, version=2)
BBOX = (13.18, 47.29, 13.40, 47.38)
TODAY = dt.date(2026, 12, 1)


def _work_dir(tmp_path):
    d = tmp_path / "test-area-v2"
    d.mkdir()
    for name in ("pistes", "lifts", "huts"):
        (d / f"{name}.geojson").write_text('{"type":"FeatureCollection","features":[]}')
    (d / "basemap.pmtiles").write_bytes(b"PMTiles-basemap")
    (d / "terrain.pmtiles").write_bytes(b"PMTiles-terrain")
    package.write_style(d, AREA.name, BBOX)
    return d


def test_style_has_sources_attribution_and_hillshade():
    style = build_style("X", (13.3, 47.3), BBOX)
    assert style["version"] == 8
    src = style["sources"]
    assert "OpenStreetMap" in src["basemap"]["attribution"]
    assert "Protomaps" in src["basemap"]["attribution"]
    assert "Mapterhorn" in src["terrain"]["attribution"]
    assert src["terrain"]["encoding"] == "terrarium"
    assert src["basemap"]["url"] == f"pmtiles://{AREA_DIR_TOKEN}/basemap.pmtiles"
    ids = [l["id"] for l in style["layers"]]
    assert "hillshade" in ids
    # Ski data is drawn above the hillshade.
    assert ids.index("pistes") > ids.index("hillshade")
    assert ids.index("lifts") > ids.index("pistes")


def test_style_layers_reference_existing_sources():
    style = build_style("X", (13.3, 47.3), BBOX)
    for layer in style["layers"]:
        if "source" in layer:
            assert layer["source"] in style["sources"], layer["id"]


# Vector layers in the Protomaps v4 basemap (checked with `pmtiles show --metadata`).
PROTOMAPS_V4_LAYERS = {"boundaries", "buildings", "earth", "landcover", "landuse",
                       "places", "pois", "roads", "water"}


def test_style_uses_only_protomaps_v4_layers():
    style = build_style("X", (13.3, 47.3), BBOX)
    used = {l["source-layer"] for l in style["layers"] if l.get("source") == "basemap"}
    assert used <= PROTOMAPS_V4_LAYERS, used - PROTOMAPS_V4_LAYERS


def test_manifest_lists_files_with_hashes(tmp_path):
    d = _work_dir(tmp_path)
    m = package.write_manifest(d, AREA, BBOX, {"lifts": 0}, "https://x/20261128.pmtiles", TODAY)
    paths = {f["path"] for f in m["files"]}
    assert {"basemap.pmtiles", "terrain.pmtiles", "pistes.geojson", "lifts.geojson",
            "huts.geojson", "style.json"} <= paths
    assert "manifest.json" not in paths
    assert all(len(f["sha256"]) == 64 for f in m["files"])
    assert m["id"] == "test-area" and m["version"] == 2
    assert m["created"] == "2026-12-01"
    assert m["basemap_build"] == "20261128.pmtiles"
    assert "OpenStreetMap" in m["attribution"] and "Mapterhorn" in m["attribution"]
    assert m["total_bytes"] == sum(f["bytes"] for f in m["files"])


def test_zip_contains_manifest_and_stores_pmtiles(tmp_path):
    d = _work_dir(tmp_path)
    package.write_manifest(d, AREA, BBOX, {}, "https://x/b.pmtiles", TODAY)
    z = package.make_zip(d, tmp_path / "out" / "test-area-v2.zip")
    with zipfile.ZipFile(z) as f:
        names = f.namelist()
        assert names[0] == "manifest.json"
        assert "basemap.pmtiles" in names
        assert f.getinfo("basemap.pmtiles").compress_type == zipfile.ZIP_STORED
        assert f.getinfo("pistes.geojson").compress_type == zipfile.ZIP_DEFLATED


def test_areas_index_add_and_replace(tmp_path):
    zip_path = tmp_path / "test-area-v2.zip"
    zip_path.write_bytes(b"x" * 2_500_000)
    index = tmp_path / "areas.json"
    index.write_text(json.dumps({"version": 1, "areas": [
        {"id": "test-area", "name": "Testgebied", "version": 1},
        {"id": "anders", "name": "Ander gebied", "version": 1},
    ]}))
    entry = package.update_areas_index(index, AREA, BBOX, zip_path, TODAY)
    assert entry["url"] == "test-area-v2.zip"
    assert entry["size_mb"] == 2.5
    data = json.loads(index.read_text())
    ids = [a["id"] for a in data["areas"]]
    assert sorted(ids) == ["anders", "test-area"]
    assert next(a for a in data["areas"] if a["id"] == "test-area")["version"] == 2


def test_areas_index_created_when_missing(tmp_path):
    zip_path = tmp_path / "a.zip"
    zip_path.write_bytes(b"x")
    package.update_areas_index(tmp_path / "areas.json", AREA, BBOX, zip_path, TODAY)
    data = json.loads((tmp_path / "areas.json").read_text())
    assert data["version"] == 1 and len(data["areas"]) == 1


def test_style_shows_piste_numbers_and_hut_names_early():
    style = build_style("Test", (13.3, 47.3), BBOX)
    layers = {l["id"]: l for l in style["layers"]}
    refs = layers["piste-refs"]
    assert refs["layout"]["text-field"] == ["get", "ref"]
    assert refs["minzoom"] <= 12
    assert layers["piste-labels"]["minzoom"] > refs["minzoom"]
    assert layers["hut-labels"]["minzoom"] <= 13


def test_manifest_has_emergency_numbers(tmp_path):
    import dataclasses
    area = dataclasses.replace(AREA, emergency=[{"label": "Pistenrettung", "number": "144"}])
    m = package.write_manifest(_work_dir(tmp_path), area, BBOX, {}, "https://x/20261128.pmtiles", TODAY)
    assert m["emergency"] == [{"label": "Pistenrettung", "number": "144"}]


def test_real_area_has_emergency_numbers():
    from skibuild.config import load_areas
    area = load_areas()["snow-space-salzburg"]
    assert [e["number"] for e in area.emergency if e["kind"] == "emergency"] == ["144", "140", "112"]
    lift = [e for e in area.emergency if e["kind"] == "lift"]
    assert "+43 59221" in [e["number"] for e in lift]
    assert len(lift) == 3


def test_style_has_contour_lines_under_the_pistes():
    style = build_style("Test", (13.3, 47.3), BBOX)
    ids = [l["id"] for l in style["layers"]]
    assert style["sources"]["contours"]["data"].endswith("/contours.geojson")
    assert ids.index("hillshade") < ids.index("contours") < ids.index("pistes")
    assert ids.index("contours-index") < ids.index("pistes")
    assert "contour-labels" not in ids, "no height labels on the map"
