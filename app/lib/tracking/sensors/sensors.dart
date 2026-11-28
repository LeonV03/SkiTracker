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

  void start() {
    _sub = barometerEventStream(samplingPeriod: SensorInterval.normalInterval).listen(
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

  /// Calibrated altitude for a fix, or null when there is no barometer yet.
  double? altitudeFor({double? gpsAlt, double? accuracy}) {
    final raw = _rawAlt;
    if (raw == null) return null;
    if (gpsAlt != null && (accuracy ?? 99) <= 10) {
      final diff = gpsAlt - raw;
      _offset = _offset == null ? diff : _offset! + 0.02 * (diff - _offset!);
    }
    final o = _offset;
    return o == null ? null : raw + o;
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
