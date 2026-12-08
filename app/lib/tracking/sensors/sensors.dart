import 'dart:async';
import 'dart:math' as math;

import 'package:sensors_plus/sensors_plus.dart';

/// Barometric altitude, calibrated against accurate GPS altitudes.
///
/// The barometer gives a smooth height profile but an unknown offset (weather).
/// GPS altitude is noisy but has no drift. The offset follows the GPS slowly.
class BarometerAltitude {
  StreamSubscription<BarometerEvent>? _sub;
  double? _rawAlt;
  double? _offset;
  bool available = false;

  // Plausibility: a barometer that does not move while the GPS altitude
  // changes a lot is stuck (the emulator's fixed 1013 hPa, a broken sensor).
  double? _rawMin, _rawMax, _gpsMin, _gpsMax;

  void start() {
    // Once a second is plenty (it is only read at each GPS fix) and lets the
    // phone sleep between readings; the default 5 per second does not.
    _sub = barometerEventStream(samplingPeriod: const Duration(seconds: 1)).listen(
      (e) {
        available = true;
        _rawAlt = pressureToAltitude(e.pressure);
      },
      onError: (_) => available = false, // no barometer (most emulators, some phones)
      cancelOnError: true,
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  /// Standard atmosphere: hPa → metres above sea level (offset still unknown).
  static double pressureToAltitude(double hPa) =>
      44330 * (1 - math.pow(hPa / 1013.25, 1 / 5.255).toDouble());

  /// Calibrated altitude for a fix, or null when there is no (working) barometer.
  double? altitudeFor({double? gpsAlt, double? accuracy}) {
    final raw = _rawAlt;
    if (raw == null) return null;
    _rawMin = math.min(_rawMin ?? raw, raw);
    _rawMax = math.max(_rawMax ?? raw, raw);
    if (gpsAlt != null && (accuracy ?? 99) <= 10) {
      _gpsMin = math.min(_gpsMin ?? gpsAlt, gpsAlt);
      _gpsMax = math.max(_gpsMax ?? gpsAlt, gpsAlt);
      final diff = gpsAlt - raw;
      _offset = _offset == null ? diff : _offset! + 0.02 * (diff - _offset!);
    }
    if (isStuck || !hasMoved) return null;
    final o = _offset;
    return o == null ? null : raw + o;
  }

  /// The sensor has shown it measures height changes (at least 3 m). Until
  /// then it is not trusted: the calibrated value would only be a lagging copy
  /// of the GPS altitude.
  bool get hasMoved => _rawMax != null && (_rawMax! - _rawMin!) >= 3;

  /// GPS went up or down more than 50 m while the barometer moved less than 5 m.
  bool get isStuck {
    if (_gpsMax == null || _rawMax == null) return false;
    return (_gpsMax! - _gpsMin!) > 50 && (_rawMax! - _rawMin!) < 5;
  }

  /// For tests: feed a pressure reading without the sensor.
  void debugSetPressure(double hPa) {
    available = true;
    _rawAlt = pressureToAltitude(hPa);
  }
}

/// Wakes the GPS from the `still` profile when the phone moves.
class MotionWatcher {
  StreamSubscription<UserAccelerometerEvent>? _sub;
  int _strong = 0;

  /// Calls [onMove] when there is clear movement (a few strong samples in a row).
  void start(void Function() onMove) {
    _sub?.cancel();
    _strong = 0;
    _sub = userAccelerometerEventStream(samplingPeriod: SensorInterval.normalInterval).listen(
      (e) {
        final a = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
        _strong = a > 1.5 ? _strong + 1 : 0;
        if (_strong >= 5) {
          _strong = 0;
          onMove();
        }
      },
      onError: (_) {},
      cancelOnError: true,
    );
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
