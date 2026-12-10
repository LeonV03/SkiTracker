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

  /// "Ski je nog?": from [askFrom] on, after [askAfter] without a run or lift.
  static const askFrom = (hour: 16, minute: 30);
  static const askAfter = Duration(minutes: 30);
  static const askCheckEvery = Duration(minutes: 1);
  Timer? _askTimer;
  DateTime? _askedAt;
  bool _askShown = false;

  bool get visible => _visible;

  void start() {
    notifier.onAction = _onAction;
    recorder.addListener(_onRecorder);
    _onRecorder();
  }

  void stop() {
    recorder.removeListener(_onRecorder);
    notifier.onAction = null;
    _askTimer?.cancel();
    _askTimer = null;
  }

  void _onRecorder() {
    update();
    // The check runs only while recording: a cheap Dart timer, no extra GPS.
    final watch = recorder.state == RecorderState.recording && !recorder.isReplay;
    if (watch && _askTimer == null) {
      _askTimer = Timer.periodic(askCheckEvery, (_) => checkStillSkiing());
    } else if (!watch && _askTimer != null) {
      _askTimer!.cancel();
      _askTimer = null;
    }
    if (!watch) {
      _askedAt = null;
      _clearAsk();
    }
  }

  /// The last run or lift of the day, or the (re)start of the recording.
  DateTime? lastActivity() {
    DateTime? last = recorder.activeSince;
    for (final s in recorder.analysis?.segments ?? const <Segment>[]) {
      if (s.type != SegmentType.run && s.type != SegmentType.lift) continue;
      if (last == null || s.end.isAfter(last)) last = s.end;
    }
    return last;
  }

  /// Asks "Ben je nog aan het skiën?" late in the day without runs or lifts.
  /// Again [askAfter] after "Ja, doorgaan". Returns whether it asked now.
  bool checkStillSkiing() {
    if (recorder.state != RecorderState.recording || recorder.isReplay) return false;
    final now = _now();
    final last = lastActivity();
    if (last == null) return false;
    final asked = _askedAt;
    if (asked != null && last.isAfter(asked)) _clearAsk(); // skiing again
    if (!shouldAskStillSkiing(now: now, lastActivity: last, askedAt: asked)) return false;
    _askedAt = now;
    _askShown = true;
    unawaited(notifier.askStillSkiing());
    return true;
  }

  void _clearAsk() {
    if (!_askShown) return;
    _askShown = false;
    unawaited(notifier.clearAsk());
  }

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
      case NoticeAction.keepGoing:
        // Android removed the question; ask again after another [askAfter].
        _askShown = false;
        _askedAt = _now();
      case NoticeAction.stop:
        _askShown = false;
        unawaited(recorder.stop());
    }
  }
}

/// True when it is late in the day (from 16:30, local time) and there was no
/// run or lift for [RecordingNotificationController.askAfter], counted from
/// the last activity or the last time we asked, whichever is later.
bool shouldAskStillSkiing({required DateTime now, required DateTime lastActivity, DateTime? askedAt}) {
  final local = now.toLocal();
  const from = RecordingNotificationController.askFrom;
  if (local.hour * 60 + local.minute < from.hour * 60 + from.minute) return false;
  final since = (askedAt != null && askedAt.isAfter(lastActivity)) ? askedAt : lastActivity;
  return now.difference(since) >= RecordingNotificationController.askAfter;
}
