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

/// One day from the history: the same view as "Vandaag", analysed again from
/// the stored points. Needs the area on this phone for pistes and lifts.
class HistoryDayScreen extends StatefulWidget {
  const HistoryDayScreen({
    super.key,
    required this.db,
    required this.recording,
    required this.areaName,
    this.area,
    this.repository,
  });

  final AppDatabase db;
  final Recording recording;
  final String areaName;

  /// Null when the area of that day is not downloaded (anymore).
  final InstalledArea? area;
  final AreasRepository? repository;

  @override
  State<HistoryDayScreen> createState() => _HistoryDayScreenState();
}

class _HistoryDayScreenState extends State<HistoryDayScreen> {
  late final Future<DayAnalysis?> _analysis = _load();

  Future<DayAnalysis?> _load() async {
    final area = widget.area, repo = widget.repository;
    if (area == null || repo == null) return null;
    final points = await widget.db.pointsOf(widget.recording.id);
    if (points.isEmpty) return null;
    return analyseTrack(await repo.geo(area), points);
  }

  @override
  Widget build(BuildContext context) {
    final date = longDate(DateTime.fromMillisecondsSinceEpoch(widget.recording.startedAtMs));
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
            return DayView(
              leading: back,
              title: date[0].toUpperCase() + date.substring(1),
              subtitle: widget.areaName,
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
