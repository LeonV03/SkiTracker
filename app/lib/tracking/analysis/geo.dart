import 'dart:math' as math;

/// Geometry helpers on (lon, lat) in degrees. Accurate enough at ski-area scale.
const earthRadiusM = 6371000.0;

class LonLat {
  const LonLat(this.lon, this.lat);

  final double lon;
  final double lat;
}

double _rad(double d) => d * math.pi / 180;

double haversineM(double lon1, double lat1, double lon2, double lat2) {
  final p1 = _rad(lat1), p2 = _rad(lat2);
  final dp = p2 - p1, dl = _rad(lon2 - lon1);
  final a = math.pow(math.sin(dp / 2), 2) +
      math.cos(p1) * math.cos(p2) * math.pow(math.sin(dl / 2), 2);
  return 2 * earthRadiusM * math.asin(math.sqrt(a));
}

/// Result of projecting a point on a polyline.
class Projection {
  const Projection(this.distanceM, this.alongM, this.lengthM);

  /// Distance from the point to the line.
  final double distanceM;

  /// Distance along the line from its first vertex to the projected point.
  final double alongM;

  /// Total length of the line.
  final double lengthM;

  double get fraction => lengthM == 0 ? 0 : alongM / lengthM;
}

/// A polyline with precomputed local metric coordinates and a bounding box.
class Polyline {
  Polyline(List<LonLat> coords) : coords = List.unmodifiable(coords) {
    var minLon = double.infinity, minLat = double.infinity;
    var maxLon = -double.infinity, maxLat = -double.infinity;
    for (final c in coords) {
      minLon = math.min(minLon, c.lon);
      maxLon = math.max(maxLon, c.lon);
      minLat = math.min(minLat, c.lat);
      maxLat = math.max(maxLat, c.lat);
    }
    this.minLon = minLon;
    this.minLat = minLat;
    this.maxLon = maxLon;
    this.maxLat = maxLat;
    var total = 0.0;
    final cum = <double>[0];
    for (var i = 1; i < coords.length; i++) {
      total += haversineM(coords[i - 1].lon, coords[i - 1].lat, coords[i].lon, coords[i].lat);
      cum.add(total);
    }
    lengthM = total;
    _cumulative = cum;
  }

  final List<LonLat> coords;
  late final double minLon, minLat, maxLon, maxLat;
  late final double lengthM;
  late final List<double> _cumulative;

  LonLat get first => coords.first;
  LonLat get last => coords.last;

  /// Quick reject: is (lon, lat) within ~[marginM] of the bounding box?
  bool near(double lon, double lat, double marginM) {
    final dLat = marginM / 111320;
    final dLon = marginM / (111320 * math.cos(_rad(lat)));
    return lon >= minLon - dLon &&
        lon <= maxLon + dLon &&
        lat >= minLat - dLat &&
        lat <= maxLat + dLat;
  }

  Projection project(double lon, double lat) {
    final kx = math.cos(_rad(lat)) * earthRadiusM * math.pi / 180;
    const ky = earthRadiusM * math.pi / 180;
    final px = lon * kx, py = lat * ky;
    var best = double.infinity;
    var bestAlong = 0.0;
    for (var i = 0; i < coords.length - 1; i++) {
      final ax = coords[i].lon * kx, ay = coords[i].lat * ky;
      final bx = coords[i + 1].lon * kx, by = coords[i + 1].lat * ky;
      final dx = bx - ax, dy = by - ay;
      final seg2 = dx * dx + dy * dy;
      var t = seg2 == 0 ? 0.0 : ((px - ax) * dx + (py - ay) * dy) / seg2;
      t = t.clamp(0.0, 1.0);
      final cx = ax + t * dx, cy = ay + t * dy;
      final d = math.sqrt((px - cx) * (px - cx) + (py - cy) * (py - cy));
      if (d < best) {
        best = d;
        bestAlong = _cumulative[i] + t * (_cumulative[i + 1] - _cumulative[i]);
      }
    }
    if (coords.length == 1) {
      best = haversineM(lon, lat, coords[0].lon, coords[0].lat);
    }
    return Projection(best, bestAlong, lengthM);
  }
}
