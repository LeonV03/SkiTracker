import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/remote/live_models.dart';
import '../../widgets/format.dart';
import 'leaderboard_controller.dart';

/// "Piste-wedstrijden": per piste the fastest full descent of each member,
/// in the same period as the leaderboard above it.
class PisteCompetitionsView extends StatelessWidget {
  const PisteCompetitionsView({super.key, required this.board, required this.myId, this.maxShown = 8});

  final LeaderboardController board;
  final String? myId;
  final int maxShown;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: board,
      builder: (context, _) {
        final all = board.competitions;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Piste-wedstrijden',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
            const SizedBox(height: 2),
            const Text('Snelste tijd van boven tot onder over een hele piste. Stoppen of halverwege instappen telt niet.',
                style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textQuiet)),
            const SizedBox(height: 6),
            if (all.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Nog geen tijden. Rij een piste helemaal uit om mee te doen.',
                    style: TextStyle(fontSize: 14, color: AppColors.textSoft)),
              ),
            for (final c in all.take(maxShown)) _CompetitionRow(c: c, myId: myId),
            if (all.length > maxShown)
              TextButton(
                onPressed: () => _showAll(context, all),
                child: Text('Alle ${all.length} pistes'),
              ),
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
              children: [for (final c in all) _CompetitionRow(c: c, myId: myId)],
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
  const _CompetitionRow({required this.c, required this.myId});

  final PisteCompetition c;
  final String? myId;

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
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.surface2))),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Container(
              width: 6,
              height: 36,
              decoration: BoxDecoration(
                color: pisteColor(c.pisteClass),
                borderRadius: BorderRadius.circular(3),
                border: c.pisteClass == 'black' ? Border.all(color: const Color(0xFF4A6A8C)) : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                  Text('${km(c.lengthM)} · ${c.leader.name}${leaderIsMe ? ' (jij)' : ''} · $mine',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Icon(Icons.emoji_events_outlined, size: 18, color: AppColors.accent),
            const SizedBox(width: 4),
            Text(raceTime(c.leader.bestSeconds),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.accent)),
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
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                Text(c.name, style: Theme.of(context).textTheme.titleLarge),
                Text('${pisteClassName(c.pisteClass)} · ${km(c.lengthM)}',
                    style: const TextStyle(fontSize: 14, color: AppColors.textSoft)),
                const SizedBox(height: 12),
                for (final (i, e) in c.entries.indexed)
                  Container(
                    constraints: const BoxConstraints(minHeight: 52),
                    decoration:
                        const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.surface2))),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 26,
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textQuiet)),
                        ),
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
                              Text(e.userId == myId ? '${e.name} (jij)' : e.name,
                                  style: const TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                              Text(
                                  '${kmh(e.avgKmh)} gemiddeld · ${e.attempts}× gereden'
                                  '${i == 0 ? '' : ' · +${raceTime(e.bestSeconds - c.leader.bestSeconds)}'}',
                                  style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
                            ],
                          ),
                        ),
                        Text(raceTime(e.bestSeconds),
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: i == 0 ? AppColors.accent : AppColors.text)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
}
