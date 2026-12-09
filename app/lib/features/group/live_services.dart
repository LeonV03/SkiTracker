import 'dart:async';

import '../../data/local/database.dart';
import '../../data/local/settings_store.dart';
import '../../data/remote/live_models.dart';
import '../../data/remote/live_sharer.dart';
import '../../data/remote/outbox_sync.dart';
import '../../tracking/recorder.dart';
import 'friends_controller.dart';
import 'group_controller.dart';
import 'leaderboard_controller.dart';
import 'meetups_controller.dart';

/// Everything that shares with the group, wired together once in main.
class LiveServices {
  LiveServices._(this.outbox, this.friends, this.leaderboard, this._sharer, this.meetups);

  factory LiveServices({
    required AppDatabase db,
    required SettingsStore settings,
    required GroupController group,
    required Recorder recorder,
    LiveBackend? backend,
  }) {
    final outbox = OutboxSync(
      db: db,
      backend: backend,
      // The server needs your profile, which exists once you are in a group.
      canSend: () => group.group != null && group.userId != null,
    );
    group.onSharingChanged = (groupId, sharing) async {
      await outbox.queueSharing(groupId, sharing);
      await outbox.flush(force: true);
    };
    recorder.onRunsSaved = (recordingId) async {
      await outbox.queueRuns(recordingId);
      await outbox.flush();
    };
    final sharer = backend == null ? null : LiveSharer(recorder: recorder, group: group, backend: backend);
    sharer?.start();
    final leaderboard = LeaderboardController(group: group, settings: settings, backend: backend);
    final meetups = MeetupsController(group: group, settings: settings, outbox: outbox, backend: backend);
    // Your runs reach the server a moment after the analysis: fetch the
    // leaderboard again then, or the group tab shows the old standing. Only
    // while it is on screen (runs go out every 30 s while recording).
    final meetupsOnSent = outbox.onSent;
    outbox.onSent = () {
      meetupsOnSent?.call();
      if (leaderboard.onScreen) unawaited(leaderboard.refresh());
    };
    return LiveServices._(
      outbox,
      FriendsController(db: db, group: group, backend: backend),
      leaderboard,
      sharer,
      meetups,
    );
  }

  final OutboxSync outbox;
  final FriendsController friends;
  final LeaderboardController leaderboard;
  final LiveSharer? _sharer;
  final MeetupsController meetups;

  /// After start, back in the foreground or pull to refresh.
  Future<void> sync() => outbox.flush(force: true);

  void dispose() {
    _sharer?.stop();
    outbox.dispose();
    friends.dispose();
    leaderboard.dispose();
    meetups.dispose();
  }
}

/// Sends what waited as soon as you are signed in and in a group, and again
/// when you join another group (runs of today then reach the new group).
void flushWhenSignedIn(GroupController group, LiveServices live) {
  String? flushedFor;
  void listener() {
    final ready = group.userId != null ? group.group?.id : null;
    if (ready != null && ready != flushedFor) {
      flushedFor = ready;
      unawaited(live.sync());
    }
  }

  group.addListener(listener);
  listener();
}
