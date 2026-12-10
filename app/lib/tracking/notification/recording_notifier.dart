import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the recording notification shows.
@immutable
class RecordingNotice {
  const RecordingNotice({
    required this.title,
    required this.text,
    required this.bigText,
    required this.paused,
    this.clockBase,
    this.watch = const {},
  });

  /// The same day, as separate values for the Galaxy Watch tile and screen
  /// (WatchLink.kt): speed, distance, runs, top, down, where, elapsedMs.
  final Map<String, Object> watch;

  final String title;

  /// One line under the title (collapsed notification).
  final String text;

  /// The expanded notification.
  final String bigText;

  /// Paused: the button reads "Hervatten" instead of "Pauze".
  final bool paused;

  /// The moment the recording clock would read 0:00. The phone ticks the clock
  /// itself, so it needs no updates. Null hides the clock.
  final DateTime? clockBase;

  Map<String, Object?> toMap() => {
        'title': title,
        'text': text,
        'bigText': bigText,
        'paused': paused,
        'clockBaseMs': clockBase?.millisecondsSinceEpoch,
        'watch': watch,
      };

  /// Same content; the clock base is left out (it shifts by milliseconds).
  bool sameContent(RecordingNotice? other) =>
      other != null &&
      other.title == title &&
      other.text == text &&
      other.bigText == bigText &&
      other.paused == paused &&
      (other.clockBase == null) == (clockBase == null);

  @override
  String toString() => 'RecordingNotice($title | $text | $bigText | paused: $paused)';
}

/// A tap on a button in a notification: Pauze / Hervatten in the live one,
/// "Ja, doorgaan" (keepGoing) / "Stop opname" (stop) in "Ski je nog?".
enum NoticeAction { pause, resume, keepGoing, stop }

/// The fixed notification during a recording. Platform code stays behind this
/// interface (CLAUDE.md: Android first, iOS possible).
abstract interface class RecordingNotifier {
  /// Shows or updates the notification. On Android this also starts the
  /// foreground service that keeps the recording going when the app is closed.
  Future<void> show(RecordingNotice notice);

  /// Removes the notification and stops the service.
  Future<void> hide();

  /// Called when a button in a notification is tapped.
  set onAction(void Function(NoticeAction action)? handler);

  /// Shows "Ben je nog aan het skiën?" with "Ja, doorgaan" and "Stop opname".
  Future<void> askStillSkiing();

  /// Removes that question (activity again, or the recording stopped).
  Future<void> clearAsk();
}

/// Android: RecordingService.kt via a method channel.
class AndroidRecordingNotifier implements RecordingNotifier {
  AndroidRecordingNotifier() {
    _channel.setMethodCallHandler((call) async {
      final action = switch (call.method) {
        'pause' => NoticeAction.pause,
        'resume' => NoticeAction.resume,
        'keepGoing' => NoticeAction.keepGoing,
        'stop' => NoticeAction.stop,
        _ => null,
      };
      if (action != null) _onAction?.call(action);
    });
  }

  static const _channel = MethodChannel('nl.skitracker/recording');
  void Function(NoticeAction action)? _onAction;

  @override
  set onAction(void Function(NoticeAction action)? handler) => _onAction = handler;

  @override
  Future<void> show(RecordingNotice notice) => _channel.invokeMethod<void>('show', notice.toMap());

  @override
  Future<void> hide() => _channel.invokeMethod<void>('hide');

  @override
  Future<void> askStillSkiing() => _channel.invokeMethod<void>('askStillSkiing');

  @override
  Future<void> clearAsk() => _channel.invokeMethod<void>('clearAsk');
}

/// Web, and iOS for now (iOS shows its own blue location bar).
class NoRecordingNotifier implements RecordingNotifier {
  @override
  set onAction(void Function(NoticeAction action)? handler) {}

  @override
  Future<void> show(RecordingNotice notice) async {}

  @override
  Future<void> hide() async {}

  @override
  Future<void> askStillSkiing() async {}

  @override
  Future<void> clearAsk() async {}
}

RecordingNotifier platformRecordingNotifier() =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android ? AndroidRecordingNotifier() : NoRecordingNotifier();
