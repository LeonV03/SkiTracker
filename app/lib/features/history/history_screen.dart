import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/local/database.dart';
import '../../data/remote/group_models.dart';
import '../../tracking/recorder.dart' show sourceTestRide;
import '../../widgets/format.dart';
import '../group/group_controller.dart';

/// "Geschiedenis": your own days (on the phone, also offline) and your groups
/// with their vacation report.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.db,
    required this.group,
    required this.areaName,
    required this.onOpenDay,
    required this.onOpenGroup,
  });

  final AppDatabase db;
  final GroupController group;
  final String? Function(String? areaId) areaName;
  /// Open a day or group; the list reloads when it comes back (deleted?).
  final Future<void> Function(Recording recording) onOpenDay;
  final Future<void> Function(Group group) onOpenGroup;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  bool _groups = false;
  late Future<List<RecordingSummary>> _days = widget.db.recordingSummaries();
  late Future<List<Group>> _groupList = widget.group.history();

  Future<void> _reload() async {
    setState(() {
      _days = widget.db.recordingSummaries();
      _groupList = widget.group.history();
    });
    await Future.wait([_days, _groupList]);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: _reload,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          children: [
            Text('Geschiedenis',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Mijn dagen'), icon: Icon(Icons.person_outline)),
                ButtonSegment(value: true, label: Text('Groepen'), icon: Icon(Icons.group_outlined)),
              ],
              selected: {_groups},
              onSelectionChanged: (s) => setState(() => _groups = s.first),
            ),
            const SizedBox(height: 16),
            if (_groups) _groupItems() else _dayItems(),
          ],
        ),
      ),
    );
  }

  Widget _dayItems() => FutureBuilder<List<RecordingSummary>>(
        future: _days,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          if (list.isEmpty) {
            return const _Empty('Nog geen dagen. Na je eerste opname staat hij hier, ook zonder bereik.');
          }
          return Column(children: [
            for (final d in list)
              _Tile(
                key: ValueKey('day-${d.recording.id}'),
                icon: Icons.downhill_skiing,
                title: _capital(longDate(d.start)),
                subtitle: [
                  if (d.recording.source == sourceTestRide)
                    'Testrit${_suffix(widget.areaName(d.recording.areaId))}'
                  else
                    ?widget.areaName(d.recording.areaId),
                  if (d.runs > 0)
                    '${km(d.distanceM)} · ${d.runs} ${d.runs == 1 ? 'run' : 'runs'} ·${metres(d.verticalM)} ↓ · ${kmh(d.topSpeedKmh)}'
                  else
                    'Geen runs',
                ].join('\n'),
                onTap: () async {
                  await widget.onOpenDay(d.recording);
                  if (mounted) await _reload();
                },
              ),
          ]);
        },
      );

  Widget _groupItems() => FutureBuilder<List<Group>>(
        future: _groupList,
        builder: (context, snap) {
          final list = snap.data;
          if (list == null) return const Center(child: CircularProgressIndicator());
          if (list.isEmpty) {
            return const _Empty('Nog geen groepen. Maak of word lid van een groep op het tabblad Groep.');
          }
          final now = DateTime.now();
          return Column(children: [
            for (final g in list)
              _Tile(
                key: ValueKey('group-${g.id}'),
                icon: g.isClosed ? Icons.emoji_events : Icons.group,
                iconColor: g.isClosed ? const Color(0xFFF5B301) : AppColors.accent,
                title: g.name,
                subtitle: [
                  ?widget.areaName(g.areaId),
                  g.isClosed
                      ? 'Afgesloten · ${dateRange(g.period(now).$1, g.closedAt!)}'
                      : 'Loopt nog · tussenstand bekijken',
                ].join('\n'),
                onTap: () async {
                  await widget.onOpenGroup(g);
                  if (mounted) await _reload();
                },
              ),
          ]);
        },
      );

  static String _suffix(String? s) => s == null ? '' : ' · $s';

  static String _capital(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Tile extends StatelessWidget {
  const _Tile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.iconColor = AppColors.accent,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text)),
                      const SizedBox(height: 2),
                      Text(subtitle, style: const TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSoft)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.textQuiet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSoft)),
      );
}
