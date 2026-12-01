import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import 'trail_geojson.dart';

/// What the symbols on the map mean. Colors match style.json and [TrailLayers].
class MapLegend extends StatelessWidget {
  const MapLegend({super.key, this.showMeetups = true, this.showPeople = true, this.showTrail = true});

  final bool showMeetups;
  final bool showPeople;

  /// The colored trail is only on the day map, not on the live map.
  final bool showTrail;

  static Future<void> show(
    BuildContext context, {
    bool showMeetups = true,
    bool showPeople = true,
    bool showTrail = true,
  }) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => MapLegend(showMeetups: showMeetups, showPeople: showPeople, showTrail: showTrail),
      );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          children: [
            Text('Legenda', style: Theme.of(context).textTheme.titleLarge),
            const _Header('Pistes'),
            const _Row(_Line(AppColors.pisteBlue), 'Blauw', 'Makkelijk'),
            const _Row(_Line(AppColors.pisteRed), 'Rood', 'Gemiddeld'),
            const _Row(_Line(AppColors.pisteBlack), 'Zwart', 'Moeilijk'),
            const _Row(_Line(Color(0xFFEA580C), dashed: true), 'Skiroute', 'Niet geprepareerd, gestippeld'),
            const _Header('Op de berg'),
            const _Row(_Line(Color(0xFF111827), width: 2), 'Lift', 'Dunne zwarte lijn met naam'),
            const _Row(_Dot(AppColors.hut, size: 12), 'Hut', 'Bruine stip met naam'),
            if (showPeople) ...const [
              _Header('Mensen'),
              _Row(_Dot(AppColors.accentOnMap, size: 16, halo: true), 'Jij', 'Blauwe stip'),
              _Row(_Dot(Color(0xFFF472B6), size: 14), 'Vrienden', 'Stip in hun eigen kleur, met naam'),
              _Row(_Dot(Color(0x73F472B6), size: 14), 'Oude positie', 'Vervaagd: langer dan 10 minuten geleden'),
            ],
            if (showMeetups) const _Row(_Pin(), 'Afspreekpunt', 'Rode pin met tijd en plek'),
            if (showTrail) ...const [
              _Header('Jouw spoor'),
              _SpeedBar(),
              _Row(_Line(Color(0xFF475569), dashed: true), 'In de lift', 'Grijze stippellijn'),
              _Row(_Line(AppColors.accentOnMap), 'Overig', 'Lopen of langzaam bewegen'),
            ],
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 6),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: AppColors.textQuiet)),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.symbol, this.title, this.subtitle);

  final Widget symbol;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            // Symbols sit on the light map color, as on the map itself.
            Container(
              width: 48,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.map, borderRadius: BorderRadius.circular(6)),
              child: symbol,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                  Text(subtitle, style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.color, {this.dashed = false, this.width = 4});

  final Color color;
  final bool dashed;
  final double width;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(36, 10), painter: _LinePainter(color, dashed, width));
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.color, this.dashed, this.width);

  final Color color;
  final bool dashed;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    if (!dashed) {
      canvas.drawLine(Offset(2, y), Offset(size.width - 2, y), paint);
      return;
    }
    for (var x = 2.0; x < size.width - 2; x += 9) {
      canvas.drawLine(Offset(x, y), Offset((x + 4).clamp(0, size.width - 2), y), paint);
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.color != color || old.dashed != dashed;
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, {required this.size, this.halo = false});

  final Color color;
  final double size;
  final bool halo;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: halo ? Colors.white : const Color(0xFF0A1A2F), width: halo ? 3 : 2),
          boxShadow: halo ? [BoxShadow(color: color.withValues(alpha: 0.3), blurRadius: 0, spreadRadius: 5)] : null,
        ),
      );
}

class _Pin extends StatelessWidget {
  const _Pin();

  @override
  Widget build(BuildContext context) => const Icon(Icons.location_on, size: 26, color: meetupColor);
}

/// Color of meetup pins on the map and in the legend.
const meetupColor = Color(0xFFE11D48);

class _SpeedBar extends StatelessWidget {
  const _SpeedBar();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Afdaling, gekleurd op snelheid',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
            const SizedBox(height: 6),
            Container(
              height: 12,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: LinearGradient(colors: [for (final (_, hex) in trailSpeedStops) colorFromHex(hex)]),
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final (i, (kmh, _)) in trailSpeedStops.indexed)
                  Text('${kmh.round()}${i == trailSpeedStops.length - 1 ? '+' : ''} km/u',
                      style: const TextStyle(fontSize: 12, color: AppColors.textQuiet)),
              ],
            ),
          ],
        ),
      );
}
