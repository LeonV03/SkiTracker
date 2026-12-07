import 'dart:async';
import 'dart:math' show min;

import 'package:flutter/foundation.dart';

import '../../features/group/group_controller.dart';
import '../../tracking/location/gps_profile.dart';
import '../../tracking/recorder.dart';
import 'group_models.dart';
import 'live_models.dart';

/// Sends your position to the group while recording (docs/BATTERIJ.md):
/// one small HTTP upsert per interval, no open connection. Old positions are
/// not queued: only the latest one matters.
class LiveSharer {
  LiveSharer({
    required this.recorder,
    required this.group,
    required this.backend,
    DateTime Function()? now,
    this.tickEvery = const Duration(seconds: 5),
  }) : _now = now ?? DateTime.now;

  final Recorder recorder;
  final GroupController group;
  final LiveBackend backend;
  final Duration tickEvery;
  final DateTime Function() _now;

  /// Standing still or in a hut: nothing changes, so send rarely.
  static const stillInterval = Duration(minutes: 5);
  static const backoff = [Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5), Duration(minutes: 10)];

  static Duration intervalFor(BatteryMode mode) => switch (mode) {
        BatteryMode.zuinig => const Duration(seconds: 60),
        BatteryMode.normaal => const Duration(seconds: 30),
        BatteryMode.precies => const Duration(seconds: 15),
      };

  static LiveStatus statusFor(GpsProfile profile, {required bool nearHut}) => switch (profile) {
        GpsProfile.lift => LiveStatus.lift,
        GpsProfile.still => nearHut ? LiveStatus.hut : LiveStatus.pauze,
        GpsProfile.run || GpsProfile.slow => LiveStatus.piste,
      };

  Timer? _timer;
  bool _sending = false;
  DateTime? lastSentAt;
  LiveStatus? lastStatus;
  DateTime? retryAt;
  int _failures = 0;

  void start() {
    recorder.addListener(_onRecorder);
    _onRecorder();
  }

  void stop() {
    recorder.removeListener(_onRecorder);
    _timer?.cancel();
    _timer = null;
  }

  /// The timer only runs while recording: no wake-ups otherwise.
  void _onRecorder() {
    final recording = recorder.state == RecorderState.recording;
    if (recording && _timer == null) {
      _timer = Timer.periodic(tickEvery, (_) => unawaited(tick()));
    } else if (!recording && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  /// Sends when due. Returns true when a position went out.
  Future<bool> tick() async {
    final g = group.group;
    final uid = group.userId;
    final p = recorder.lastPoint;
    if (_sending || g == null || g.isClosed || uid == null || p == null || !group.sharing) return false;
    if (recorder.state != RecorderState.recording) return false;

    final now = _now();
    if (retryAt != null && now.isBefore(retryAt!)) return false;

    final geo = recorder.geo;
    final status = statusFor(recorder.profile, nearHut: geo?.nearestHut(p.lon, p.lat) != null);
    final wait = recorder.profile == GpsProfile.still ? stillInterval : intervalFor(recorder.batteryMode);
    final due = lastSentAt == null || status != lastStatus || now.difference(lastSentAt!) >= wait;
    if (!due) return false;

    _sending = true;
    try {
      await backend.upsertLivePosition(LivePosition(
        userId: uid,
        groupId: g.id,
        lat: p.lat,
        lon: p.lon,
        status: status,
        speedKmh: double.parse(recorder.speedKmh.toStringAsFixed(1)),
        recordedAt: p.time,
      ));
      lastSentAt = now;
      lastStatus = status;
      _failures = 0;
      retryAt = null;
      return true;
    } on GroupException catch (e) {
      debugPrint('live: ${e.message}');
      _failures++;
      retryAt = now.add(backoff[min(_failures, backoff.length) - 1]);
      return false;
    } finally {
      _sending = false;
    }
  }
}
