import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/areas_repository.dart';
import '../../data/areas/area_store.dart';
import '../../data/local/database.dart';
import '../../tracking/analysis/day_analysis.dart';
import '../../tracking/recorder.dart';
import '../../widgets/format.dart';
import '../day/day_map_screen.dart';
import '../day/day_screen.dart';
import 'confirm_delete.dart';

/// One day from the history: the same view as "Vandaag", analysed again from
/// the stored points. Needs the area on this phone for pistes and lifts.
class HistoryDayScreen extends StatefulWidget {
  const HistoryDayScreen({
    super.key,
    required this.db,
    required this.recordings,
    required this.areaName,
    this.area,
    this.repository,
    this.onDelete,
  });

  final AppDatabase db;
  /// The recordings of this day, oldest first (one, or more when the
  /// recording was stopped and started again with an older version).
  final List<Recording> recordings;
  final String areaName;

  /// Null when the area of that day is not downloaded (anymore).
  final InstalledArea? area;
  final AreasRepository? repository;

  /// Deletes this day; false when that is not possible (still recording).
  final Future<bool> Function()? onDelete;

  @override
  State<HistoryDayScreen> createState() => _HistoryDayScreenState();
}

class _HistoryDayScreenState extends State<HistoryDayScreen> {
  late final Future<DayAnalysis?> _analysis = _load();

  Recording get _first => widget.recordings.first;

  Future<DayAnalysis?> _load() async {
    final area = widget.area, repo = widget.repository;
    if (area == null || repo == null) return null;
    final points = await widget.db.pointsOfAll([for (final r in widget.recordings) r.id]);
    if (points.isEmpty) return null;
    return analyseTrack(await repo.geo(area), points, testRide: _first.source == sourceTestRide);
  }

  @override
  Widget build(BuildContext context) {
    final date = longDate(DateTime.fromMillisecondsSinceEpoch(_first.startedAtMs));
    final area = widget.area, repo = widget.repository;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<DayAnalysis?>(
          future: _analysis,
          builder: (context, snap) {
            final back = IconButton(
              tooltip: 'Terug',
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            );
            if (snap.connectionState != ConnectionState.done) {
              return Column(children: [
                Align(alignment: Alignment.centerLeft, child: back),
                const Expanded(child: Center(child: CircularProgressIndicator())),
              ]);
            }
            final delete = widget.onDelete;
            return DayView(
              leading: back,
              trailing: delete == null
                  ? null
                  : DeleteButton(
                      tooltip: 'Dag verwijderen',
                      onPressed: () async {
                        final ok = await confirmDelete(context,
                            title: 'Dag verwijderen?',
                            body: '$date wordt van je telefoon verwijderd. De runs van die dag tellen dan ook '
                                'niet meer mee in het leaderboard van je groep.');
                        if (!ok || !context.mounted) return;
                        if (await delete()) {
                          if (context.mounted) Navigator.of(context).pop();
                        } else if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                              content: Text('Deze dag wordt nog opgenomen. Stop eerst de opname.')));
                        }
                      },
                    ),
              title: date[0].toUpperCase() + date.substring(1),
              subtitle: _first.source == sourceTestRide ? 'Testrit · ${widget.areaName}' : widget.areaName,
              testRide: _first.source == sourceTestRide,
              analysis: snap.data,
              emptyText: area == null
                  ? 'Download ${widget.areaName} onder Gebieden om deze dag op de kaart en per run te zien.'
                  : 'Geen punten opgeslagen voor deze dag.',
              dayMap: area == null || repo == null
                  ? null
                  : (context, analysis, selected) => DayMap(
                        key: ValueKey(area.folderName),
                        area: area,
                        repository: repo,
                        analysis: analysis,
                        selectedRun: selected,
                      ),
            );
          },
        ),
      ),
      backgroundColor: AppColors.background,
    );
  }
}
