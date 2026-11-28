import math

import pytest

from skibuild.geo import haversine_m, line_length_m, pad_bbox, point_line_distance_m


def test_haversine_one_degree_latitude():
    assert haversine_m(13.0, 47.0, 13.0, 48.0) == pytest.approx(111_195, rel=1e-3)


def test_pad_bbox_one_km():
    bbox = (13.2, 47.3, 13.4, 47.4)
    padded = pad_bbox(bbox, 1.0)
    # 1 km north/south and east/west at the bbox middle.
    assert haversine_m(13.3, 47.4, 13.3, padded[3]) == pytest.approx(1000, rel=0.01)
    mid = (47.3 + 47.4) / 2
    assert haversine_m(13.4, mid, padded[2], mid) == pytest.approx(1000, rel=0.01)
    assert padded[0] < bbox[0] and padded[1] < bbox[1]


def test_point_line_distance():
    line = [(13.0, 47.0), (13.01, 47.0)]
    # 0.001 deg north is ~111 m.
    assert point_line_distance_m((13.005, 47.001), line) == pytest.approx(111, rel=0.01)
    # Beyond the end: distance to the end point.
    d = point_line_distance_m((13.02, 47.0), line)
    assert d == pytest.approx(0.01 * 111_195 * math.cos(math.radians(47)), rel=0.01)


def test_line_length():
    assert line_length_m([(13.0, 47.0), (13.0, 47.01), (13.0, 47.02)]) == pytest.approx(2224, rel=1e-3)
