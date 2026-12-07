import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/remote/live_models.dart';
import '../../widgets/format.dart';
import 'leaderboard_controller.dart';

/// Small map of the piste of a competition; null when the area is not on this phone.
typedef PisteMapBuilder = Widget Function(BuildContext context, PisteCompetition competition);

const gold = Color(0xFFF5B301);
const silver = Color(0xFFC6CFD8);
const bronze = Color(0xFFCD7F32);

/// Trophy color for place 1, 2 and 3 (0-based); null after that.
Color? medalColor(int index) => switch (index) {
  0 => gold,
  1 => silver,
  2 => bronze,
  _ => null,
};

/// "Pistes" tab of the leaderboard: per piste the fastest full descent of
/// each member, in the chosen period. Tap a piste for its ranking and map.
class PisteCompetitionsView extends StatelessWidget {
  const PisteCompetitionsView({super.key, required this.board, required this.myId, this.maxShown = 8, this.pisteMap});

  final LeaderboardController board;
  final String? myId;
  final int maxShown;
  final PisteMapBuilder? pisteMap;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: board,
      builder: (context, _) {
        final all = board.competitions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 10),
            const Text(
              'Snelste tijd van boven tot onder over een hele piste. Tik op een piste voor de stand en de kaart.',
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textQuiet),
            ),
            const SizedBox(height: 4),
            if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Nog geen tijden. Rij een piste helemaal uit, zonder te stoppen, om mee te doen.',
                  style: TextStyle(fontSize: 14, color: AppColors.textSoft),
                ),
              ),
            for (final c in all.take(maxShown)) _CompetitionRow(c: c, myId: myId, pisteMap: pisteMap),
            if (all.length > maxShown)
              TextButton(onPressed: () => _showAll(context, all), child: Text('Alle ${all.length} pistes')),
          ],
        );
      },
    );
  }

  void _showAll(BuildContext context, List<PisteCompetition> all) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [for (final c in all) _CompetitionRow(c: c, myId: myId, pisteMap: pisteMap)],
        ),
      ),
    ),
  );
}

Color pisteColor(String cls) => switch (cls) {
  'blue' => AppColors.pisteBlue,
  'red' => AppColors.pisteRed,
  'black' => AppColors.pisteBlack,
  'skiroute' => const Color(0xFFEA580C),
  _ => AppColors.surface2,
};

class _CompetitionRow extends StatelessWidget {
  const _CompetitionRow({required this.c, required this.myId, this.pisteMap});

  final PisteCompetition c;
  final String? myId;
  final PisteMapBuilder? pisteMap;

  @override
  Widget build(BuildContext context) {
    final place = c.placeOf(myId);
    final leaderIsMe = c.leader.userId == myId;
    final mine = place == null
        ? 'Jij: nog geen tijd'
        : leaderIsMe
        ? 'Jij staat bovenaan'
        : 'Jij: ${place}e van ${c.entries.length}';
    return InkWell(
      onTap: () => _showRanking(context),
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.surface2)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            _PisteBar(cls: c.pisteClass),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text),
                  ),
                  Text(
                    '${km(c.lengthM)} · ${c.leader.name}${leaderIsMe ? ' (jij)' : ''} · $mine',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, color: AppColors.textQuiet),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.emoji_events, size: 18, color: gold),
            const SizedBox(width: 4),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  raceTime(c.leader.bestSeconds),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: gold),
                ),
                Text(
                  kmh(c.leader.avgKmh),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSoft),
                ),
              ],
            ),
            const Icon(Icons.chevron_right, size: 20, color: AppColors.textQuiet),
          ],
        ),
      ),
    );
  }

  void _showRanking(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [
            Row(
              children: [
                _PisteBar(cls: c.pisteClass),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: Theme.of(context).textTheme.titleLarge),
                      Text(
                        '${pisteClassName(c.pisteClass)} · ${km(c.lengthM)}',
                        style: const TextStyle(fontSize: 14, color: AppColors.textSoft),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (pisteMap != null) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(height: 220, child: pisteMap!(context, c)),
              ),
            ],
            const SizedBox(height: 12),
            for (final (i, e) in c.entries.indexed)
              Container(
                constraints: const BoxConstraints(minHeight: 52),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.surface2)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 30,
                      child: medalColor(i) == null
                          ? Text(
                              '${i + 1}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textQuiet,
                              ),
                            )
                          : Icon(Icons.emoji_events, size: 22, color: medalColor(i), semanticLabel: '${i + 1}e plaats'),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: colorFromHex(e.color), shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            e.userId == myId ? '${e.name} (jij)' : e.name,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text),
                          ),
                          Text(
                            '${e.attempts}× gereden'
                            '${i == 0 ? '' : ' · +${raceTime(e.bestSeconds - c.leader.bestSeconds)}'}',
                            style: const TextStyle(fontSize: 13, color: AppColors.textQuiet),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          raceTime(e.bestSeconds),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: i == 0 ? gold : AppColors.text,
                          ),
                        ),
                        Text(
                          '${kmh(e.avgKmh)} gem.',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSoft),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Colored bar with the piste class.
class _PisteBar extends StatelessWidget {
  const _PisteBar({required this.cls});

  final String cls;

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 36,
    decoration: BoxDecoration(
      color: pisteColor(cls),
      borderRadius: BorderRadius.circular(3),
      border: cls == 'black' ? Border.all(color: const Color(0xFF4A6A8C)) : null,
    ),
  );
}
