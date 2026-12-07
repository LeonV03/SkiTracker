import numpy as np

from skibuild.contours import _px_to_lonlat, _simplify
from skibuild.elevation import lonlat_to_tile_px


def test_simplify_keeps_corners_and_drops_straight_points():
    line = np.array([[0, 0], [1, 0.01], [2, 0], [3, 0], [3, 1], [3, 2]], dtype=float)
    out = _simplify(line, 0.5)
    assert out.tolist() == [[0, 0], [3, 0], [3, 2]]


def test_pixels_back_to_lon_lat():
    lon, lat, z, size = 13.3, 47.33, 12, 512
    tx, ty, fx, fy = lonlat_to_tile_px(lon, lat, z, size)
    (back,) = _px_to_lonlat(np.array([[fx, fy]]), z, size, tx, ty)
    assert abs(back[0] - lon) < 1e-5 and abs(back[1] - lat) < 1e-5
