"""MapLibre style in the winter palette of docs/ONTWERP.md.

Paths in the style contain AREA_DIR_TOKEN; the app replaces it with the local
folder where the package was unpacked (e.g. "pmtiles://file:///.../basemap.pmtiles").
"""
from __future__ import annotations

AREA_DIR_TOKEN = "{{AREA_DIR}}"

ATTRIBUTION_BASEMAP = (
    '<a href="https://www.openstreetmap.org/copyright">© OpenStreetMap</a> · '
    '<a href="https://protomaps.com">Protomaps</a>'
)
ATTRIBUTION_TERRAIN = '<a href="https://mapterhorn.com/attribution">© Mapterhorn</a>'
ATTRIBUTION_OSM = '<a href="https://www.openstreetmap.org/copyright">© OpenStreetMap</a>'

FONT_REGULAR = "Noto Sans Regular"
FONT_MEDIUM = "Noto Sans Medium"
FONT_ITALIC = "Noto Sans Italic"
FONTS = [FONT_REGULAR, FONT_MEDIUM, FONT_ITALIC]

C = {
    "snow": "#F4F8FB",
    "forest": "#CFE0D5",
    "rock": "#E9ECEF",
    "glacier": "#FFFFFF",
    "settlement": "#E6ECF1",
    "water": "#A9CBE6",
    "water_line": "#7FB0D8",
    "road": "#FFFFFF",
    "road_case": "#CFD9E3",
    "path": "#B8C6D4",
    "building": "#DCE3EA",
    "label": "#2B3F55",
    "label_halo": "#F4F8FB",
    "lift": "#111827",
    "hut": "#7C4A1E",
    "hillshade_shadow": "#2B4560",
    "contour": "#9A7B5B",
    "contour_label": "#7A5C3E",
    "hillshade_highlight": "#FFFFFF",
}


def _src(path: str) -> str:
    return f"pmtiles://{AREA_DIR_TOKEN}/{path}"


def build_style(name: str, center: tuple[float, float], bbox: tuple) -> dict:
    piste_width = ["interpolate", ["linear"], ["zoom"], 11, 1.6, 14, 3.2, 17, 7]
    # White edge under each piste so it stands out from the relief.
    casing_width = ["interpolate", ["linear"], ["zoom"], 11, 3, 14, 5.6, 17, 10]
    # Numbers are on their own layer (piste-refs); names only up close.
    label_text = ["coalesce", ["get", "name"], ""]
    halo = {"text-halo-color": C["label_halo"], "text-halo-width": 1.4, "text-color": C["label"]}

    layers = [
        {"id": "background", "type": "background", "paint": {"background-color": C["snow"]}},
        {"id": "earth", "type": "fill", "source": "basemap", "source-layer": "earth",
         "paint": {"fill-color": C["snow"]}},
        {"id": "landcover-forest", "type": "fill", "source": "basemap", "source-layer": "landcover",
         "filter": ["in", ["get", "kind"], ["literal", ["forest", "wood", "scrub"]]],
         "paint": {"fill-color": C["forest"], "fill-opacity": 0.9}},
        {"id": "landcover-rock", "type": "fill", "source": "basemap", "source-layer": "landcover",
         "filter": ["==", ["get", "kind"], "barren"],
         "paint": {"fill-color": C["rock"]}},
        {"id": "landcover-glacier", "type": "fill", "source": "basemap", "source-layer": "landcover",
         "filter": ["==", ["get", "kind"], "glacier"],
         "paint": {"fill-color": C["glacier"]}},
        {"id": "landuse-forest", "type": "fill", "source": "basemap", "source-layer": "landuse",
         "filter": ["in", ["get", "kind"], ["literal", ["forest", "wood", "nature_reserve"]]],
         "paint": {"fill-color": C["forest"], "fill-opacity": 0.6}},
        {"id": "landuse-settlement", "type": "fill", "source": "basemap", "source-layer": "landuse",
         "filter": ["in", ["get", "kind"],
                    ["literal", ["residential", "commercial", "industrial", "retail"]]],
         "paint": {"fill-color": C["settlement"]}},
        {"id": "water", "type": "fill", "source": "basemap", "source-layer": "water",
         "filter": ["==", ["geometry-type"], "Polygon"],
         "paint": {"fill-color": C["water"]}},
        {"id": "water-line", "type": "line", "source": "basemap", "source-layer": "water",
         "filter": ["==", ["geometry-type"], "LineString"],
         "paint": {"line-color": C["water_line"],
                   "line-width": ["interpolate", ["linear"], ["zoom"], 12, 0.6, 16, 2]}},
        {"id": "hillshade", "type": "hillshade", "source": "terrain",
         "paint": {"hillshade-shadow-color": C["hillshade_shadow"],
                   "hillshade-highlight-color": C["hillshade_highlight"],
                   "hillshade-accent-color": C["hillshade_shadow"],
                   # Strong relief like a printed piste map: steep slopes and
                   # gullies show at a glance.
                   "hillshade-exaggeration": 0.9,
                   "hillshade-illumination-direction": 315}},
        # Contour lines: thin every 50 m, thicker every 250 m (with labels below).
        {"id": "contours", "type": "line", "source": "contours", "minzoom": 12,
         "filter": ["!", ["get", "index"]],
         "paint": {"line-color": C["contour"], "line-opacity": 0.45,
                   "line-width": ["interpolate", ["linear"], ["zoom"], 12, 0.4, 16, 0.9]}},
        {"id": "contours-index", "type": "line", "source": "contours", "minzoom": 10.5,
         "filter": ["get", "index"],
         "paint": {"line-color": C["contour"], "line-opacity": 0.65,
                   "line-width": ["interpolate", ["linear"], ["zoom"], 10.5, 0.6, 16, 1.6]}},
        {"id": "roads-path", "type": "line", "source": "basemap", "source-layer": "roads",
         "filter": ["==", ["get", "kind"], "path"], "minzoom": 13,
         "paint": {"line-color": C["path"], "line-width": 0.8, "line-dasharray": [2, 1.5]}},
        {"id": "roads-case", "type": "line", "source": "basemap", "source-layer": "roads",
         "filter": ["in", ["get", "kind"], ["literal", ["highway", "major_road", "minor_road"]]],
         "layout": {"line-cap": "round", "line-join": "round"},
         "paint": {"line-color": C["road_case"],
                   "line-width": ["interpolate", ["linear"], ["zoom"], 10, 1.2, 16, 7]}},
        {"id": "roads", "type": "line", "source": "basemap", "source-layer": "roads",
         "filter": ["in", ["get", "kind"], ["literal", ["highway", "major_road", "minor_road"]]],
         "layout": {"line-cap": "round", "line-join": "round"},
         "paint": {"line-color": C["road"],
                   "line-width": ["interpolate", ["linear"], ["zoom"], 10, 0.6, 16, 5]}},
        {"id": "buildings", "type": "fill", "source": "basemap", "source-layer": "buildings",
         "minzoom": 14, "paint": {"fill-color": C["building"]}},

        # Ski data on top of the basemap.
        {"id": "piste-areas", "type": "fill", "source": "pistes",
         "filter": ["==", ["geometry-type"], "Polygon"],
         "paint": {"fill-color": ["get", "color"], "fill-opacity": 0.2}},
        {"id": "piste-casing", "type": "line", "source": "pistes",
         "filter": ["==", ["geometry-type"], "LineString"],
         "layout": {"line-cap": "round", "line-join": "round"},
         "paint": {"line-color": "#FFFFFF", "line-width": casing_width, "line-opacity": 0.85}},
        {"id": "pistes", "type": "line", "source": "pistes",
         "filter": ["all", ["==", ["geometry-type"], "LineString"], ["!", ["get", "dashed"]]],
         "layout": {"line-cap": "round", "line-join": "round"},
         "paint": {"line-color": ["get", "color"], "line-width": piste_width}},
        {"id": "skiroutes", "type": "line", "source": "pistes",
         "filter": ["all", ["==", ["geometry-type"], "LineString"], ["get", "dashed"]],
         "paint": {"line-color": ["get", "color"], "line-width": piste_width,
                   "line-dasharray": [2, 1.5]}},
        {"id": "lifts", "type": "line", "source": "lifts",
         "paint": {"line-color": C["lift"],
                   "line-width": ["interpolate", ["linear"], ["zoom"], 11, 1, 16, 2.5]}},
        {"id": "huts", "type": "circle", "source": "huts", "minzoom": 11.5,
         "paint": {"circle-color": C["hut"], "circle-stroke-color": "#FFFFFF",
                   "circle-stroke-width": 2,
                   "circle-radius": ["interpolate", ["linear"], ["zoom"], 11.5, 4, 14, 6, 16, 9]}},

        # Labels.
        # Piste number as a badge: white digits on the piste color, like the
        # signs on the slope. From far out, so you can always find "24a".
        {"id": "contour-labels", "type": "symbol", "source": "contours", "minzoom": 13,
         "filter": ["get", "index"],
         "layout": {"symbol-placement": "line", "symbol-spacing": 350,
                    "text-field": ["concat", ["to-string", ["get", "ele"]], " m"],
                    "text-font": [FONT_REGULAR], "text-size": 10},
         "paint": {"text-color": C["contour_label"], "text-halo-color": C["label_halo"],
                   "text-halo-width": 1.2}},
        {"id": "piste-refs", "type": "symbol", "source": "pistes", "minzoom": 11.5,
         "filter": ["all", ["==", ["geometry-type"], "LineString"], ["has", "ref"],
                    ["!=", ["get", "ref"], ""]],
         "layout": {"symbol-placement": "line", "symbol-spacing": 220,
                    "text-field": ["get", "ref"], "text-font": [FONT_MEDIUM],
                    "text-size": ["interpolate", ["linear"], ["zoom"], 11.5, 11, 15, 14],
                    "text-rotation-alignment": "viewport", "text-keep-upright": True,
                    "text-padding": 4},
         "paint": {"text-color": "#FFFFFF", "text-halo-color": ["get", "color"],
                   "text-halo-width": 3.2}},
        {"id": "piste-labels", "type": "symbol", "source": "pistes", "minzoom": 14.5,
         "filter": ["all", ["==", ["geometry-type"], "LineString"], ["has", "name"]],
         "layout": {"symbol-placement": "line", "text-field": label_text,
                    "text-font": [FONT_MEDIUM], "text-size": 11},
         "paint": {**halo, "text-color": ["get", "color"]}},
        {"id": "lift-labels", "type": "symbol", "source": "lifts", "minzoom": 12.5,
         "layout": {"symbol-placement": "line", "text-field": ["coalesce", ["get", "name"], ""],
                    "text-font": [FONT_MEDIUM], "text-size": 11},
         "paint": halo},
        {"id": "hut-labels", "type": "symbol", "source": "huts", "minzoom": 12.5,
         "layout": {"text-field": ["coalesce", ["get", "name"], ""], "text-font": [FONT_MEDIUM],
                    "text-size": ["interpolate", ["linear"], ["zoom"], 12.5, 12, 16, 15],
                    "text-offset": [0, 0.9], "text-anchor": "top", "text-max-width": 9},
         "paint": {"text-color": C["hut"], "text-halo-color": "#FFFFFF", "text-halo-width": 2}},
        {"id": "peaks", "type": "symbol", "source": "basemap", "source-layer": "pois",
         "filter": ["all", ["==", ["get", "kind"], "peak"], ["has", "name"]], "minzoom": 11,
         "layout": {"text-field": ["case", ["has", "elevation"],
                                   ["concat", ["get", "name"], "\n",
                                    ["to-string", ["round", ["get", "elevation"]]], " m"],
                                   ["get", "name"]],
                    "text-font": [FONT_ITALIC], "text-size": 10},
         "paint": halo},
        {"id": "places", "type": "symbol", "source": "basemap", "source-layer": "places",
         "filter": ["in", ["get", "kind"], ["literal", ["locality", "neighbourhood"]]],
         "layout": {"text-field": ["get", "name"], "text-font": [FONT_MEDIUM],
                    "text-size": ["interpolate", ["linear"], ["zoom"], 10, 11, 15, 15]},
         "paint": halo},
    ]

    return {
        "version": 8,
        "name": f"SkiTracker – {name}",
        "center": [center[0], center[1]],
        "zoom": 12.5,
        "metadata": {"skitracker:bbox": list(bbox), "skitracker:area_dir_token": AREA_DIR_TOKEN},
        "glyphs": f"{AREA_DIR_TOKEN}/fonts/{{fontstack}}/{{range}}.pbf",
        "sources": {
            "basemap": {"type": "vector", "url": _src("basemap.pmtiles"),
                        "attribution": ATTRIBUTION_BASEMAP},
            "terrain": {"type": "raster-dem", "url": _src("terrain.pmtiles"),
                        "encoding": "terrarium", "attribution": ATTRIBUTION_TERRAIN},
            "pistes": {"type": "geojson", "data": f"{AREA_DIR_TOKEN}/pistes.geojson",
                       "attribution": ATTRIBUTION_OSM},
            "lifts": {"type": "geojson", "data": f"{AREA_DIR_TOKEN}/lifts.geojson"},
            "huts": {"type": "geojson", "data": f"{AREA_DIR_TOKEN}/huts.geojson"},
            "contours": {"type": "geojson", "data": f"{AREA_DIR_TOKEN}/contours.geojson"},
        },
        "layers": layers,
    }
