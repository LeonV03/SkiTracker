/// One location fix. Comes from the GPS, from replay, or from a GPX file.
class TrackPoint {
  const TrackPoint({
    required this.time,
    required this.lat,
    required this.lon,
    this.gpsAlt,
    this.baroAlt,
    this.speed,
    this.accuracy,
  });

  final DateTime time;
  final double lat;
  final double lon;

  /// Altitude from the GPS in metres (noisy, ±10 m).
  final double? gpsAlt;

  /// Altitude from the barometer in metres, calibrated (smooth, drifts slowly).
  final double? baroAlt;

  /// Speed from the GPS (Doppler) in m/s, when the device reports it.
  final double? speed;

  /// Horizontal accuracy in metres (68 %).
  final double? accuracy;

  /// Best available altitude: barometer for the shape, else GPS.
  double? get alt => baroAlt ?? gpsAlt;

  TrackPoint copyWith({double? baroAlt}) => TrackPoint(
        time: time,
        lat: lat,
        lon: lon,
        gpsAlt: gpsAlt,
        baroAlt: baroAlt ?? this.baroAlt,
        speed: speed,
        accuracy: accuracy,
      );
}
