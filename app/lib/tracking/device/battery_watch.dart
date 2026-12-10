import 'dart:async';

import 'package:flutter/foundation.dart';

import '../recorder.dart';
import 'device.dart';

/// Battery level during a recording, and when it will probably be empty.
///
/// Battery (docs/BATTERIJ.md): it only reads the level, every [every], and only
/// while recording. No sensors, no GPS.
class BatteryWatch extends ChangeNotifier {
  BatteryWatch({required this.recorder, required this.device, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  static const every = Duration(minutes: 2);

  final Recorder recorder;
  final Device device;
  final DateTime Function() _now;

  final List<BatterySample> _samples = [];
  Timer? _timer;

  int? get percent => _samples.lastOrNull?.percent;

  /// Estimated moment the battery is empty; null until there is enough data.
  DateTime? get emptyAt => estimateEmptyAt(_samples);

  void start() {
    recorder.addListener(_onRecorder);
    _onRecorder();
  }

  @override
  void dispose() {
    recorder.removeListener(_onRecorder);
    _timer?.cancel();
    super.dispose();
  }

  void _onRecorder() {
    final recording = recorder.state == RecorderState.recording && !recorder.isReplay;
    if (recording && _timer == null) {
      _timer = Timer.periodic(every, (_) => read());
      unawaited(read());
    } else if (!recording && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  /// Reads the level once.
  Future<void> read() async {
    final p = await device.batteryPercent();
    if (p == null) return;
    add(BatterySample(_now(), p));
  }

  @visibleForTesting
  void add(BatterySample s) {
    // Charged in between (power bank, lift station): the old trend is over.
    if (_samples.isNotEmpty && s.percent > _samples.last.percent) _samples.clear();
    _samples.add(s);
    notifyListeners();
  }
}

@immutable
class BatterySample {
  const BatterySample(this.time, this.percent);
  final DateTime time;
  final int percent;
}

/// Straight line from the first to the last sample. Needs at least 20 minutes
/// and 2 % used, else the estimate jumps around too much.
DateTime? estimateEmptyAt(List<BatterySample> samples) {
  if (samples.length < 2) return null;
  final first = samples.first, last = samples.last;
  final span = last.time.difference(first.time);
  final used = first.percent - last.percent;
  if (span < const Duration(minutes: 20) || used < 2) return null;
  final msPerPercent = span.inMilliseconds / used;
  return last.time.add(Duration(milliseconds: (last.percent * msPerPercent).round()));
}

/// "Accu 64% · tot ~16:40", "Accu 80% · genoeg voor vandaag" or "Accu 64%".
/// [low] is true when it will not last until 17:00.
({String text, bool low}) batteryLabel(int percent, DateTime? emptyAt, {required DateTime now}) {
  final base = 'Accu $percent%';
  if (emptyAt == null) return (text: base, low: percent <= 15);
  final end = emptyAt.toLocal();
  final today = now.toLocal();
  final sameDay = end.year == today.year && end.month == today.month && end.day == today.day;
  if (!sameDay || end.hour >= 20) return (text: '$base · genoeg voor vandaag', low: false);
  // Round down to 10 minutes: an estimate, and better too early than too late.
  final m = end.minute - end.minute % 10;
  final at = '${end.hour}:${m.toString().padLeft(2, '0')}';
  return (text: '$base · tot ~$at', low: end.hour < 17);
}
