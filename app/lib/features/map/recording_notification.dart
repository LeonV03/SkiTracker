import 'dart:async';

import '../../tracking/analysis/day_analysis.dart';
import '../../tracking/location/gps_profile.dart';
import '../../tracking/location/location_source.dart';
import '../../tracking/notification/recording_notifier.dart';
import '../../tracking/recorder.dart';
import '../../widgets/format.dart';

/// Where you are, in words: "Op piste 7 · rood", "In de lift · Shuttle".
String whereLabel(Recorder r) {
  if (r.state == RecorderState.paused) return 'Gepauzeerd';
  if (r.lastPoint == null) return 'Zoekt GPS…';
  final lift = r.currentLift;
  if (lift != null) return 'In de lift · ${lift.name}';
  final piste = r.currentPiste;
  if (piste != null) {
    final label = piste.ref != null ? 'piste ${piste.ref}' : (piste.name ?? 'piste');
    return 'Op $label · ${pisteClassName(piste.pisteClass)}';
  }
  return switch (r.profile) {
    GpsProfile.still => 'Stil · GPS spaarstand',
    GpsProfile.slow => 'Langzaam',
    _ => 'Onderweg',
  };
}

/// The text of the notification, from the day so far.
RecordingNotice noticeFor({
  required bool paused,
  required double speedKmh,
  required DayStats stats,
  required Duration elapsed,
  required String where,
  required DateTime now,
}) {
  final totals = 'Runs ${stats.runs} · top ${kmh(stats.topSpeedKmh)} · ${metres(stats.verticalDownM)} omlaag';
  final watch = <String, Object>{
    'speed': paused ? '–' : '${speedKmh.round()}',
    'distance': km(stats.skiDistanceM),
    'runs': stats.runs,
    'top': kmh(stats.topSpeedKmh),
    'down': metres(stats.verticalDownM),
    'where': where,
    'elapsedMs': elapsed.inMilliseconds,
  };
  if (paused) {
    final short = '${km(stats.skiDistanceM)} · ${stats.runs} ${stats.runs == 1 ? 'run' : 'runs'} · ${hoursMinutes(elapsed)}';
    return RecordingNotice(
      title: 'Opname gepauzeerd',
      text: short,
      bigText: '$short\n$totals',
      paused: true,
      watch: watch,
    );
  }
  return RecordingNotice(
    title: '${kmh(speedKmh)} · ${km(stats.skiDistanceM)}',
    text: where,
    bigText: '$where\n$totals',
    paused: false,
    clockBase: now.subtract(elapsed),
    watch: watch,
  );
}

/// Keeps the recording notification up to date and handles its Pauze /
/// Hervatten button. Shown while recording, and while paused after that;
/// gone when the recording stops. Not for a replay (test mode).
///
/// Battery (docs/BATTERIJ.md): at most once per 5 s, once per 30 s when
/// standing still. The clock in the notification ticks on its own.
class RecordingNotificationController {
  RecordingNotificationController({
    required this.recorder,
    required this.notifier,
    required this.resumeSource,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  static const every = Duration(seconds: 5);
  static const stillEvery = Duration(seconds: 30);

  final Recorder recorder;
  final RecordingNotifier notifier;

  /// The GPS to continue with after "Hervatten" in the notification.
  final LocationSource Function() resumeSource;
  final DateTime Function() _now;

  RecorderState? _state;
  RecordingNotice? _sent;
  DateTime? _sentAt;
  bool _visible = false;
  bool _replay = false;

  bool get visible => _visible;

  void start() {
    notifier.onAction = _onAction;
    recorder.addListener(_onRecorder);
    _onRecorder();
  }

  void stop() {
    recorder.removeListener(_onRecorder);
    notifier.onAction = null;
  }

  void _onRecorder() => update();

  /// Sends the notification if it is due. Returns whether something was sent.
  bool update() {
    final r = recorder;
    final stateChanged = r.state != _state;
    _state = r.state;
    if (r.state == RecorderState.recording) _replay = r.isReplay;

    if (r.state == RecorderState.idle || _replay) {
      if (_visible) {
        _visible = false;
        _sent = null;
        unawaited(notifier.hide());
      }
      return false;
    }
    // A recording left open from before comes back paused: no notification
    // until it is resumed.
    if (r.state == RecorderState.paused && !_visible) return false;

    final now = _now();
    final interval = r.profile == GpsProfile.still ? stillEvery : every;
    final last = _sentAt;
    if (!stateChanged && last != null && now.difference(last) < interval) return false;

    final notice = noticeFor(
      paused: r.state == RecorderState.paused,
      speedKmh: r.speedKmh,
      stats: r.stats,
      elapsed: r.elapsed,
      where: whereLabel(r),
      now: now,
    );
    if (notice.sameContent(_sent)) return false;
    _sent = notice;
    _sentAt = now;
    _visible = true;
    unawaited(notifier.show(notice));
    return true;
  }

  void _onAction(NoticeAction action) {
    switch (action) {
      case NoticeAction.pause:
        unawaited(recorder.pause());
      case NoticeAction.resume:
        if (recorder.state == RecorderState.paused) unawaited(recorder.resume(resumeSource()));
    }
  }
}
