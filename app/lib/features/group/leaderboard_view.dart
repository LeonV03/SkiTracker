import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../data/remote/live_models.dart';
import '../../widgets/format.dart';
import 'friends_controller.dart';
import 'leaderboard_controller.dart';
import 'piste_competitions_view.dart';

/// Tabs Snelheid / Km / Hoogte with one row per member (design screen 5).
class LeaderboardView extends StatelessWidget {
  const LeaderboardView({
    super.key,
    required this.board,
    required this.myId,
    this.friends,
    this.pisteMap,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final LeaderboardController board;
  final String? myId;
  final FriendsController? friends;
  final DateTime Function() _now;

  /// Small map of a piste in the Pistes tab.
  final PisteMapBuilder? pisteMap;

  static String format(LeaderboardMetric m, LeaderboardRow r) => switch (m) {
        LeaderboardMetric.speed => kmh(r.topSpeedKmh),
        LeaderboardMetric.km => km(r.distanceKm * 1000),
        LeaderboardMetric.pistes => '',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([board, ?friends]),
      builder: (context, _) {
        final rows = board.rows;
        final now = _now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Leaderboard',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
            const SizedBox(height: 8),
            // Own row: next to the title the chips did not fit on a phone.
            Row(
              children: [
                for (final (i, p) in LeaderboardPeriod.values.indexed)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
                      child: ChoiceChip(
                        label: SizedBox(
                          width: double.infinity,
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(p.label, maxLines: 1)),
                        ),
                        selected: board.period == p,
                        onSelected: (_) => board.setPeriod(p),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: board.period == p ? AppColors.background : AppColors.textSoft,
                        ),
                        selectedColor: AppColors.accent,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.border),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  for (final m in LeaderboardMetric.values)
                    Expanded(
                      child: Semantics(
                        selected: board.metric == m,
                        button: true,
                        child: InkWell(
                          onTap: () => board.setMetric(m),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            height: AppTheme.minTapTarget,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: board.metric == m ? AppColors.text : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (m == LeaderboardMetric.pistes) ...[
                                  const Icon(Icons.emoji_events, size: 16, color: gold),
                                  const SizedBox(width: 4),
                                ],
                                Text(m.label,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: board.metric == m ? AppColors.background : AppColors.textSoft,
                                    )),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (board.fromCache)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  board.updatedAt == null
                      ? 'Geen bereik. Het leaderboard verschijnt als je weer verbinding hebt.'
                      : 'Geen bereik · stand van ${agoText(now.difference(board.updatedAt!))}',
                  style: const TextStyle(fontSize: 13, color: AppColors.textQuiet),
                ),
              ),
            if (!board.fromCache && rows.isEmpty && board.loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (board.metric == LeaderboardMetric.pistes)
              PisteCompetitionsView(board: board, myId: myId, pisteMap: pisteMap)
            else
            for (final (i, r) in rows.indexed)
              _Row(
                rank: i + 1,
                row: r,
                isMe: r.userId == myId,
                // Nothing yet (no runs in this period): no trophy, no place.
                scored: board.metric.valueOf(r) > 0,
                value: board.metric.valueOf(r) > 0 ? format(board.metric, r) : '–',
                status: r.userId == myId ? null : friends?.byId(r.userId),
                now: now,
              ),
          ],
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.rank,
    required this.row,
    required this.isMe,
    required this.scored,
    required this.value,
    required this.status,
    required this.now,
  });

  final int rank;
  final LeaderboardRow row;
  final bool isMe;
  final bool scored;
  final String value;
  final Friend? status;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final sub = status == null ? null : friendStatusLine(status!, now);
    return Container(
      constraints: const BoxConstraints(minHeight: 54),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.surface2))),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: !scored
                ? const SizedBox.shrink()
                : medalColor(rank - 1) == null
                ? Text('$rank',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textQuiet))
                : Icon(Icons.emoji_events, size: 20, color: medalColor(rank - 1), semanticLabel: '${rank}e plaats'),
          ),
          const SizedBox(width: 4),
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(color: colorFromHex(row.color), shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(isMe ? '${row.name} (jij)' : row.name,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                if (sub != null) Text(sub, style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
              ],
            ),
          ),
          Text(value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: rank == 1 && scored ? gold : (scored ? AppColors.text : AppColors.textQuiet),
              )),
        ],
      ),
    );
  }
}
