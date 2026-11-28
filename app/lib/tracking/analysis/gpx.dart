import 'package:xml/xml.dart';

import 'track_point.dart';

/// Approximate horizontal accuracy (m) from HDOP, for files that only have HDOP.
const _metresPerHdop = 5.0;

/// Reads all track points (`trkpt`) from a GPX 1.0/1.1 document, in order.
List<TrackPoint> parseGpx(String text) {
  final doc = XmlDocument.parse(text);
  final points = <TrackPoint>[];
  for (final pt in doc.findAllElements('trkpt')) {
    final lat = double.tryParse(pt.getAttribute('lat') ?? '');
    final lon = double.tryParse(pt.getAttribute('lon') ?? '');
    final timeText = pt.getElement('time')?.innerText;
    if (lat == null || lon == null || timeText == null) continue;
    final time = DateTime.tryParse(timeText.trim());
    if (time == null) continue;
    final ele = double.tryParse(pt.getElement('ele')?.innerText.trim() ?? '');
    final hdop = double.tryParse(pt.getElement('hdop')?.innerText.trim() ?? '');
    points.add(TrackPoint(
      time: time.toUtc(),
      lat: lat,
      lon: lon,
      gpsAlt: ele,
      accuracy: hdop == null ? null : hdop * _metresPerHdop,
    ));
  }
  return points;
}
