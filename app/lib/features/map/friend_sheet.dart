import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/remote/live_models.dart';
import '../../tracking/analysis/geo.dart';
import '../../widgets/format.dart';
import '../group/friends_controller.dart';

/// The friend whose dot is under a tap, or null. Works on screen distance at
/// the current zoom, so it also works where the map cannot query its layers
/// (some web builds). [radiusPx]: the dot (17 px) plus some finger.
Friend? friendAt(Iterable<Friend> friends, double lat, double lon, double zoom, {double radiusPx = 32}) {
  // MapLibre uses 512 px tiles.
  final metresPerPx = 40075016.686 * math.cos(lat * math.pi / 180) / (512 * math.pow(2, zoom));
  Friend? best;
  var bestPx = radiusPx;
  for (final f in friends) {
    if (!f.hasPosition) continue;
    final px = haversineM(lon, lat, f.lon!, f.lat!) / metresPerPx;
    if (px <= bestPx) {
      bestPx = px;
      best = f;
    }
  }
  return best;
}

/// "Bijgewerkt om 10:42 · 3 min geleden".
String updatedLine(DateTime recordedAt, DateTime now) {
  final ago = agoText(now.difference(recordedAt));
  final local = recordedAt.toLocal(), today = now.toLocal();
  final sameDay = local.year == today.year && local.month == today.month && local.day == today.day;
  final at = sameDay ? timeOfDay(recordedAt) : '${shortDate(recordedAt)} ${timeOfDay(recordedAt)}';
  return ago == 'nu' ? 'Bijgewerkt om $at · zojuist' : 'Bijgewerkt om $at · $ago';
}

/// "12 jan".
String shortDate(DateTime t) {
  const months = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];
  final l = t.toLocal();
  return '${l.day} ${months[l.month - 1]}';
}

/// What you see after tapping a friend on the map.
class FriendSheet extends StatelessWidget {
  const FriendSheet({super.key, required this.friend, required this.now});

  final Friend friend;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final f = friend;
    final stale = f.isStale(now);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(color: colorFromHex(f.color), shape: BoxShape.circle),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.text)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (f.status != null)
              Text(
                [
                  f.status!.label,
                  // Speed only while moving: in a hut or a pause it means nothing.
                  if ((f.status == LiveStatus.piste || f.status == LiveStatus.lift) &&
                      f.speedKmh != null &&
                      f.speedKmh! >= 3)
                    kmh(f.speedKmh!),
                ].join(' · '),
                style: const TextStyle(fontSize: 15, color: AppColors.text),
              ),
            if (f.recordedAt != null) ...[
              const SizedBox(height: 4),
              Text(
                updatedLine(f.recordedAt!, now),
                key: const Key('friend-updated'),
                style: TextStyle(fontSize: 15, color: stale ? const Color(0xFFFACC15) : AppColors.textSoft),
              ),
            ],
            if (stale) ...[
              const SizedBox(height: 8),
              const Text(
                'Deze positie is ouder dan 10 minuten. Misschien heeft je vriend geen bereik, '
                'of staat de opname of het delen uit.',
                style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textQuiet),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
