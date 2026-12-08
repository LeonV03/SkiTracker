import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/data/local/database.dart';
import 'package:skitracker/features/map/recording_notification.dart';
import 'package:skitracker/tracking/analysis/day_analysis.dart';
import 'package:skitracker/tracking/analysis/track_point.dart';
import 'package:skitracker/tracking/location/gps_profile.dart';
import 'package:skitracker/tracking/location/location_source.dart';
import 'package:skitracker/tracking/notification/recording_notifier.dart';
import 'package:skitracker/tracking/recorder.dart';

import '../analysis/day_analysis_test.dart' show loadGeo;

class FakeSource implements LocationSource {
  FakeSource({this.isReplay = false});

  final controller = StreamController<TrackPoint>();

  @override
  final bool isReplay;

  @override
  Stream<TrackPoint> start(GpsRequest request) => controller.stream;

  @override
  Future<void> update(GpsRequest request) async {}

  @override
  Future<void> stop() async {}
}

class FakeNotifier implements RecordingNotifier {
  final shown = <RecordingNotice>[];
  int hidden = 0;
  void Function(NoticeAction action)? handler;

  @override
  set onAction(void Function(NoticeAction action)? h) => handler = h;

  @override
  Future<void> show(RecordingNotice notice) async => shown.add(notice);

  @override
  Future<void> hide() async => hidden++;
}

void main() {
  group('noticeFor', () {
    const stats = DayStats(
      runs: 7,
      liftRides: 6,
      hutVisits: 1,
      pauses: 2,
      topSpeedKmh: 78.4,
      skiDistanceM: 18340,
      verticalDownM: 3420,
      verticalUpM: 3500,
      skiTime: Duration(hours: 1),
      liftTime: Duration(hours: 1),
    );
    final now = DateTime.utc(2027, 1, 30, 14);

    test('while recording: speed and km on top, clock from the start', () {
      final n = noticeFor(
        paused: false,
        speedKmh: 42.3,
        stats: stats,
        elapsed: const Duration(hours: 2, minutes: 14),
        where: 'Op piste 7 · rood',
        now: now,
      );
      expect(n.title, '42 km/u · 18,3 km');
      expect(n.text, 'Op piste 7 · rood');
      expect(n.bigText, 'Op piste 7 · rood\nRuns 7 · top 78 km/u · 3.420 m omlaag');
      expect(n.paused, isFalse);
      expect(n.clockBase, DateTime.utc(2027, 1, 30, 11, 46));
      expect(n.watch, {
        'speed': '42',
        'distance': '18,3 km',
        'runs': 7,
        'top': '78 km/u',
        'down': '3.420 m',
        'where': 'Op piste 7 · rood',
        'elapsedMs': const Duration(hours: 2, minutes: 14).inMilliseconds,
      });
    });

    test('paused: no speed, no running clock', () {
      final n = noticeFor(
        paused: true,
        speedKmh: 0,
        stats: stats,
        elapsed: const Duration(hours: 2, minutes: 14),
        where: 'Gepauzeerd',
        now: now,
      );
      expect(n.title, 'Opname gepauzeerd');
      expect(n.text, '18,3 km · 7 runs · 2u 14m');
      expect(n.paused, isTrue);
      expect(n.clockBase, isNull);
    });
  });

  group('RecordingNotificationController', () {
    late AppDatabase db;
    late Recorder recorder;
    late FakeNotifier notifier;
    late RecordingNotificationController controller;
    late DateTime now;
    final geo = loadGeo();
    var resumed = 0;

    TrackPoint fix(double speed) =>
        TrackPoint(time: now, lat: 47.34, lon: 13.39, gpsAlt: 1500, speed: speed, accuracy: 5);

    Future<void> settle() => Future<void>.delayed(Duration.zero);

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      recorder = Recorder(db: db, analysisEvery: const Duration(hours: 1));
      notifier = FakeNotifier();
      now = DateTime.utc(2027, 1, 30, 11);
      resumed = 0;
      controller = RecordingNotificationController(
        recorder: recorder,
        notifier: notifier,
        resumeSource: () {
          resumed++;
          return FakeSource();
        },
        now: () => now,
      )..start();
    });

    tearDown(() async {
      controller.stop();
      await recorder.stop();
      await db.close();
    });

    test('shows on start, then at most once per 5 s', () async {
      final gps = FakeSource();
      await recorder.start(areaId: 'ssz', geo: geo, source: gps);
      expect(notifier.shown, hasLength(1));
      expect(notifier.shown.last.text, 'Zoekt GPS…');

      gps.controller.add(fix(10));
      await settle();
      expect(notifier.shown, hasLength(1), reason: 'within 5 s');

      now = now.add(const Duration(seconds: 5));
      gps.controller.add(fix(20));
      await settle();
      expect(notifier.shown, hasLength(2));
      expect(notifier.shown.last.paused, isFalse);
    });

    test('pause and resume from the notification button', () async {
      await recorder.start(areaId: 'ssz', geo: geo, source: FakeSource());

      notifier.handler!(NoticeAction.pause);
      await settle();
      expect(recorder.state, RecorderState.paused);
      expect(notifier.shown.last.paused, isTrue);
      expect(notifier.shown.last.title, 'Opname gepauzeerd');

      notifier.handler!(NoticeAction.resume);
      await settle();
      expect(resumed, 1);
      expect(recorder.state, RecorderState.recording);
      expect(notifier.shown.last.paused, isFalse);
    });

    test('gone when the recording stops', () async {
      await recorder.start(areaId: 'ssz', geo: geo, source: FakeSource());
      await recorder.stop();
      expect(notifier.hidden, 1);
      expect(controller.visible, isFalse);
    });

    test('no notification for a replay (test mode)', () async {
      await recorder.start(areaId: 'ssz', geo: geo, source: FakeSource(isReplay: true));
      expect(notifier.shown, isEmpty);
    });

    test('a recording restored as paused shows nothing until resumed', () async {
      await recorder.start(areaId: 'ssz', geo: geo, source: FakeSource());
      await recorder.pause();
      // The app restarts: a new controller sees only the paused recording.
      controller.stop();
      final fresh = FakeNotifier();
      final restarted = RecordingNotificationController(
        recorder: recorder,
        notifier: fresh,
        resumeSource: FakeSource.new,
        now: () => now,
      )..start();
      addTearDown(restarted.stop);
      expect(fresh.shown, isEmpty);

      await recorder.resume(FakeSource());
      expect(fresh.shown, hasLength(1));
    });
  });
}
