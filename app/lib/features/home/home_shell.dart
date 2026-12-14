import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/local/database.dart';
import '../../data/local/dev_options.dart';
import '../../tracking/device/battery_watch.dart';
import '../../data/remote/group_models.dart';
import '../../tracking/recorder.dart';
import '../../widgets/app_nav_bar.dart';
import '../areas/areas_controller.dart';
import '../areas/areas_screen.dart';
import '../day/day_map_screen.dart';
import '../day/day_screen.dart';
import '../group/friends_controller.dart';
import '../group/group_controller.dart';
import '../group/leaderboard_controller.dart';
import '../group/meetups_controller.dart';
import '../group/group_screen.dart';
import '../group/piste_competitions_view.dart';
import '../history/history_day_screen.dart';
import '../history/history_screen.dart';
import '../history/vacation_report_screen.dart';
import '../map/map_screen.dart';
import '../map/meetup_sheet.dart' show MeetupSeenBanner;
import '../map/piste_map.dart';
import '../map/recording_launcher.dart';
import '../welcome/welcome_screen.dart';

/// Main screen with the bottom menu. Opens on the map when an area is downloaded.
/// On the very first start it shows the welcome screen (name and color) first.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.areas,
    required this.recorder,
    required this.launcher,
    required this.group,
    this.mapBuilder,
    this.onShare = shareViaWhatsApp,
    this.friends,
    this.leaderboard,
    this.meetups,
    this.onSync,
    this.dev,
    this.battery,
  });

  final MeetupsController? meetups;

  /// Hidden options (Testrit). Without it there is no Testrit button.
  final DevOptions? dev;

  /// Battery in the live panel.
  final BatteryWatch? battery;

  final AreasController areas;
  final Recorder recorder;
  final RecordingLauncher launcher;
  final GroupController group;
  final FriendsController? friends;
  final LeaderboardController? leaderboard;

  /// Empty the outbox now (pull to refresh, back in the foreground).
  final Future<void> Function()? onSync;

  /// Replaced in widget tests: the real map needs a platform view.
  final Widget Function(BuildContext context, AreaState area)? mapBuilder;
  final ShareHandler onShare;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  AppTab? _tab;
  String? _areaId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    // No open Realtime connection in the background (docs/BATTERIJ.md).
    widget.friends?.setForeground(foreground);
    widget.meetups?.setForeground(foreground);
    if (foreground) {
      // Back in the foreground: maybe there is a connection again.
      widget.group.sync();
      widget.onSync?.call();
    }
  }

  String? _areaName(String? id) => widget.areas.areas.where((a) => a.id == id).firstOrNull?.name;

  /// The map of the day inside the Vandaag tab, when its area is on this device.
  DayMapBuilder? _dayMap(List<AreaState> ready) {
    final area = ready.where((a) => a.id == widget.recorder.areaId).firstOrNull?.installed;
    if (area == null || widget.mapBuilder != null) return null;
    final open = _dayMapOpener(ready);
    return (context, analysis, selected) => DayMap(
          key: ValueKey(area.folderName),
          area: area,
          repository: widget.areas.repository,
          analysis: analysis,
          selectedRun: selected,
          onFullScreen: open == null ? null : () => open(selected),
        );
  }

  /// Map of one piste for the competitions, when the group's area is on this device.
  PisteMapBuilder? _pisteMap(List<AreaState> ready) {
    final area = ready.where((a) => a.id == widget.group.group?.areaId).firstOrNull?.installed;
    if (area == null || widget.mapBuilder != null) return null;
    return (context, c) => PisteMap(
          key: ValueKey(c.pisteId),
          area: area,
          repository: widget.areas.repository,
          pisteId: c.pisteId,
          pisteClass: c.pisteClass,
        );
  }

  /// Opens the day map on the whole screen.
  void Function(int? run)? _dayMapOpener(List<AreaState> ready) {
    final area = ready.where((a) => a.id == widget.recorder.areaId).firstOrNull?.installed;
    if (area == null || widget.mapBuilder != null) return null;
    return (run) {
      final analysis = widget.recorder.analysis;
      if (analysis == null) return;
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => DayMapScreen(
          area: area,
          repository: widget.areas.repository,
          analysis: analysis,
          initialRun: run,
        ),
      ));
    };
  }

  Future<void> _openReport(Group g, {bool fromHistory = false}) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => VacationReportScreen(
          group: g,
          controller: widget.group,
          live: widget.leaderboard?.backend,
          canDelete: fromHistory,
        ),
      ));

  Future<void> _openHistoryDay(RecordingSummary day, List<AreaState> ready) {
    final rec = day.recording;
    final area = ready.where((a) => a.id == rec.areaId).firstOrNull?.installed;
    return Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => HistoryDayScreen(
        db: widget.recorder.db,
        recordings: day.recordings,
        areaName: _areaName(rec.areaId) ?? rec.areaId,
        area: widget.mapBuilder == null ? area : null,
        repository: widget.areas.repository,
        onDelete: () => widget.recorder.deleteDay(day.recordings.map((r) => r.id).toList()),
      ),
    ));
  }

  /// A new meetup of someone else stays on top of every tab until "Gezien".
  Widget _withSeenBanner(Widget page) {
    final c = widget.meetups;
    if (c == null) return page;
    return Stack(
      children: [
        page,
        ListenableBuilder(
          listenable: c,
          builder: (context, _) {
            final list = c.unseen;
            if (list.isEmpty) return const SizedBox.shrink();
            final m = list.first;
            final by = widget.group.members.where((x) => x.userId == m.createdBy).firstOrNull?.name ?? 'de groep';
            return Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: MeetupSeenBanner(
                    key: ValueKey('seen-${m.id}'),
                    meetup: m,
                    byName: by,
                    now: DateTime.now(),
                    more: list.length - 1,
                    onSeen: () => c.markSeen(m.id),
                    onShowMap: _tab == AppTab.map ? null : () => setState(() => _tab = AppTab.map),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.areas, widget.group, if (widget.dev != null) widget.dev!]),
      builder: (context, _) {
        if (!widget.group.loaded) return const Scaffold(body: SizedBox.shrink());
        if (widget.group.needsProfile) {
          return WelcomeScreen(onSave: widget.group.saveProfile);
        }

        final ready = widget.areas.areas.where((a) => a.canOpen).toList();
        final tab = _tab ?? (ready.isEmpty ? AppTab.areas : AppTab.map);
        final area = ready.where((a) => a.id == _areaId).firstOrNull ?? ready.firstOrNull;

        return Scaffold(
          body: _withSeenBanner(switch (tab) {
            AppTab.map => area == null
                ? _NoMap(onChoose: () => setState(() => _tab = AppTab.areas))
                : (widget.mapBuilder?.call(context, area) ??
                    MapScreen(
                      area: area.installed!,
                      repository: widget.areas.repository,
                      worksOffline: widget.areas.worksOffline,
                      recorder: widget.recorder,
                      onStartRecording: () => widget.launcher.start(context, area.installed!),
                      onStartTestRide: widget.dev?.testRide == true
                          ? () => widget.launcher.start(context, area.installed!, testRide: true)
                          : null,
                      friends: widget.friends,
                      meetups: widget.meetups,
                      battery: widget.battery,
                    )),
            AppTab.day => DayScreen(
                recorder: widget.recorder,
                areaName: _areaName,
                dayMap: _dayMap(ready),
                onFullScreen: _dayMapOpener(ready),
              ),
            AppTab.group => GroupScreen(
                controller: widget.group,
                areaId: area?.id,
                areaName: _areaName,
                onShare: widget.onShare,
                leaderboard: widget.leaderboard,
                friends: widget.friends,
                meetups: widget.meetups,
                onShowMeetup: () => setState(() => _tab = AppTab.map),
                pisteMap: _pisteMap(ready),
                onOpenReport: _openReport,
                onRefresh: () async {
                  await widget.onSync?.call();
                  await widget.friends?.refresh();
                  await widget.meetups?.refresh();
                },
              ),
            AppTab.history => HistoryScreen(
                db: widget.recorder.db,
                group: widget.group,
                areaName: _areaName,
                onOpenDay: (rec) => _openHistoryDay(rec, ready),
                onOpenGroup: (g) => _openReport(g, fromHistory: true),
              ),
            AppTab.areas => AreasScreen(
                controller: widget.areas,
                dev: widget.dev,
                onOpenMap: (id) => setState(() {
                  _areaId = id;
                  _tab = AppTab.map;
                }),
              ),
          }),
          bottomNavigationBar: AppNavBar(current: tab, onSelect: (t) => setState(() => _tab = t)),
        );
      },
    );
  }
}

class _NoMap extends StatelessWidget {
  const _NoMap({required this.onChoose});

  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.map_outlined, size: 56, color: AppColors.accent),
              const SizedBox(height: 16),
              Text('Nog geen kaart', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              const Text('Download eerst een skigebied. Daarna werkt de kaart zonder bereik.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
              const SizedBox(height: 20),
              FilledButton(onPressed: onChoose, child: const Text('Kies een gebied')),
            ],
          ),
        ),
      ),
    );
  }
}
