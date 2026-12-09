import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../tracking/analysis/day_analysis.dart';
import '../../tracking/recorder.dart';
import '../../widgets/format.dart';

/// Builds the map of the day with [selectedRun] highlighted (null: whole day).
typedef DayMapBuilder = Widget Function(BuildContext context, DayAnalysis analysis, int? selectedRun);

/// "Vandaag": day totals, the map of your day, height profile, last runs.
class DayScreen extends StatelessWidget {
  const DayScreen({super.key, required this.recorder, this.areaName, this.dayMap, this.onFullScreen});

  final Recorder recorder;
  final String? Function(String? areaId)? areaName;

  /// The map with your trail. Null when the area of the recording is not
  /// downloaded (or in widget tests).
  final DayMapBuilder? dayMap;

  /// Opens the day map on the whole screen.
  final void Function(int? run)? onFullScreen;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: recorder,
      builder: (context, _) => SafeArea(
        bottom: false,
        child: DayView(
          title: 'Vandaag',
          subtitle: [
            if (recorder.testRide) 'Testrit',
            areaName?.call(recorder.areaId) ?? 'Nog geen opname',
          ].join(' · '),
          testRide: recorder.testRide,
          analysis: recorder.analysis,
          dayMap: dayMap,
        ),
      ),
    );
  }
}

/// A day: totals, the map of the day, height profile and the runs. Used by
/// "Vandaag" and by a day from the history.
class DayView extends StatefulWidget {
  const DayView({
    super.key,
    required this.title,
    required this.subtitle,
    required this.analysis,
    this.dayMap,
    this.leading,
    this.trailing,
    this.emptyText = 'Start een opname op de kaart. Je runs en hoogtemeters verschijnen hier.',
    this.testRide = false,
  });

  /// A test ride: the distance is all distance, not only on the piste.
  final bool testRide;

  final String title;
  final String subtitle;
  final DayAnalysis? analysis;
  final DayMapBuilder? dayMap;

  /// E.g. a back button in front of the title.
  final Widget? leading;

  /// E.g. a delete button after the title.
  final Widget? trailing;
  final String emptyText;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  /// Run shown on the map (index in the runs), or null for the whole day.
  int? _selected;

  void _select(int run) => setState(() => _selected = _selected == run ? null : run);

  @override
  Widget build(BuildContext context) {
    final a = widget.analysis;
    final s = a?.stats ?? DayStats.empty;
    final dayMap = widget.dayMap;
    if (a != null && _selected != null && _selected! >= a.runs.length) _selected = null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        Row(
          children: [
            if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 4)],
            Expanded(
              child: Text(widget.title,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            ),
            ?widget.trailing,
          ],
        ),
        const SizedBox(height: 4),
        Text(widget.subtitle, style: const TextStyle(fontSize: 14, color: AppColors.textSoft)),
        const SizedBox(height: 16),
        if (a == null || a.points.isEmpty)
          Text(widget.emptyText, style: const TextStyle(color: AppColors.textSoft))
        else ...[
          // Rows of two tiles that size to their content (no squashing on narrow phones).
          _StatRow(
            _Stat('Hoogtemeters omlaag', metres(s.verticalDownM)),
            _Stat('Topsnelheid', kmh(s.topSpeedKmh), accent: true),
          ),
          const SizedBox(height: 10),
          _StatRow(_Stat(widget.testRide ? 'Afstand' : 'Afstand op piste', km(s.skiDistanceM)), _Stat('Runs', '${s.runs}')),
          const SizedBox(height: 10),
          _StatRow(
            _Stat('Tijd in de lift', hoursMinutes(s.liftTime)),
            _Stat('Tijd op de piste', hoursMinutes(s.skiTime)),
          ),
          if (dayMap != null) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text('JOUW DAG OP DE KAART',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: AppColors.textQuiet)),
                ),
                if (_selected != null)
                  TextButton(
                    onPressed: () => setState(() => _selected = null),
                    child: const Text('Hele dag'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(height: 300, child: dayMap(context, a, _selected)),
            ),
            const SizedBox(height: 6),
            Text(
              _selected == null
                  ? 'Gekleurd op snelheid: groen rustig, geel gemiddeld, paars snel. Tik op een run hieronder.'
                  : 'Run ${_selected! + 1} op de kaart. Tik nog eens om de hele dag te zien.',
              style: const TextStyle(fontSize: 12, color: AppColors.textQuiet),
            ),
          ],
          const SizedBox(height: 16),
          _Profile(analysis: a),
          const SizedBox(height: 16),
          const Text('RUNS',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.6, color: AppColors.textQuiet)),
          const SizedBox(height: 4),
          ..._runs(a, s),
        ],
      ],
    );
  }

  List<Widget> _runs(DayAnalysis a, DayStats s) {
    final runs = a.runs.toList();
    return [
      for (var i = runs.length - 1; i >= 0; i--)
        _RunRow(
          number: i + 1,
          run: runs[i],
          isTop: runs[i].topSpeedKmh == s.topSpeedKmh && s.topSpeedKmh > 0,
          selected: _selected == i,
          onTap: widget.dayMap == null ? null : () => _select(i),
        ),
    ];
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow(this.left, this.right);

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [Expanded(child: left), const SizedBox(width: 10), Expanded(child: right)],
        ),
      );
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, {this.accent = false});

  final String label;
  final String value;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: accent ? AppColors.accent : AppColors.text)),
          ),
        ],
      ),
    );
  }
}

class _Profile extends StatelessWidget {
  const _Profile({required this.analysis});

  final DayAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final pts = analysis.points;
    final huts = analysis.segments.where((s) => s.type == SegmentType.hut).toList();
    final hutText = huts.isEmpty
        ? null
        : 'Bruin vlak: pauze in een hut${huts.length == 1 ? ', ${huts.single.duration.inMinutes} min' : ''}';
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Hoogteprofiel',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFFD8E6F1))),
              Text('${timeOfDay(pts.first.time)} – ${timeOfDay(pts.last.time)}',
                  style: const TextStyle(fontSize: 12, color: AppColors.textQuiet)),
            ],
          ),
          if (_range(analysis) case (final lo, final hi)) ...[
            const SizedBox(height: 4),
            Text('Hoogste punt ${metres(hi)} · laagste ${metres(lo)}',
                key: const Key('profile-range'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text)),
          ],
          const SizedBox(height: 8),
          Semantics(
            label: 'Hoogteprofiel van de dag: ${analysis.stats.liftRides} keer omhoog in de lift',
            child: SizedBox(
              height: 160,
              width: double.infinity,
              child: CustomPaint(painter: _ProfilePainter(analysis)),
            ),
          ),
          if (hutText != null) ...[
            const SizedBox(height: 8),
            Text(hutText, style: const TextStyle(fontSize: 12, color: AppColors.textQuiet)),
          ],
        ],
      ),
    );
  }
}

/// Lowest and highest altitude of the day, or null without altitudes.
(double, double)? _range(DayAnalysis a) {
  final alts = a.altitude.whereType<double>();
  if (alts.isEmpty) return null;
  return (alts.reduce(math.min), alts.reduce(math.max));
}

/// Grid step for the height axis: at most 5 lines.
@visibleForTesting
int profileStep(double range) {
  for (final s in const [50, 100, 200, 250, 500, 1000]) {
    if (range / s <= 5) return s;
  }
  return 2000;
}

class _ProfilePainter extends CustomPainter {
  _ProfilePainter(this.a);

  final DayAnalysis a;

  @override
  void paint(Canvas canvas, Size size) {
    final pts = a.points;
    if (pts.length < 2) return;
    final t0 = pts.first.time.millisecondsSinceEpoch.toDouble();
    final t1 = pts.last.time.millisecondsSinceEpoch.toDouble();
    final alts = a.altitude.whereType<double>();
    if (alts.isEmpty || t1 <= t0) return;
    // Axis: heights on the left, times along the bottom.
    const left = 48.0, bottom = 18.0, top = 6.0;
    final w = size.width - left, h = size.height - bottom - top;
    final minAlt = alts.reduce(math.min), maxAlt = alts.reduce(math.max);
    final step = profileStep(math.max(maxAlt - minAlt, 50)).toDouble();
    final lo = (minAlt / step).floor() * step;
    final hi = math.max((maxAlt / step).ceil() * step, lo + step);
    double x(DateTime t) => left + (t.millisecondsSinceEpoch - t0) / (t1 - t0) * w;
    double y(double alt) => top + h - (alt - lo) / (hi - lo) * h;

    // A painter does not inherit the theme font: name it.
    const labelStyle = TextStyle(fontFamily: AppTheme.bodyFont, fontSize: 10.5, color: AppColors.textQuiet);
    void label(String text, Offset at, {bool right = false, bool centre = false}) {
      final tp = TextPainter(text: TextSpan(text: text, style: labelStyle), textDirection: TextDirection.ltr)..layout();
      final raw = right ? at.dx - tp.width : centre ? at.dx - tp.width / 2 : at.dx;
      // Never outside the card (the last hour label sits near the right edge).
      final dx = raw.clamp(0.0, math.max(0.0, size.width - tp.width)).toDouble();
      tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
    }

    final grid = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    for (var alt = lo; alt <= hi + 0.1; alt += step) {
      final gy = y(alt);
      canvas.drawLine(Offset(left, gy), Offset(size.width, gy), grid);
      label(metres(alt), Offset(left - 6, gy), right: true);
    }
    // A tick every hour (every two hours on long days).
    final start = pts.first.time.toLocal(), end = pts.last.time.toLocal();
    final hours = end.difference(start).inHours;
    final every = hours > 7 ? 2 : 1;
    var tick = DateTime(start.year, start.month, start.day, start.hour + 1);
    while (tick.isBefore(end)) {
      if (tick.hour % every == 0) {
        final tx = x(tick);
        canvas.drawLine(Offset(tx, top + h), Offset(tx, top + h + 3), grid);
        label('${tick.hour}:00', Offset(tx, top + h + 10), centre: true);
      }
      tick = tick.add(const Duration(hours: 1));
    }

    final hutPaint = Paint()..color = AppColors.hut.withValues(alpha: 0.5);
    for (final s in a.segments.where((s) => s.type == SegmentType.hut)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTRB(x(s.start), top + h * 0.6, math.max(x(s.end), x(s.start) + 3), top + h),
            const Radius.circular(3)),
        hutPaint,
      );
    }

    final path = Path();
    var started = false;
    // At most ~2 points per pixel: enough detail, cheap to draw.
    final every2 = math.max(1, pts.length ~/ (w * 2));
    for (var i = 0; i < pts.length; i += every2) {
      final alt = a.altitude[i];
      if (alt == null) continue;
      final dx = x(pts[i].time), dy = y(alt);
      if (!started) {
        path.moveTo(dx, dy);
        started = true;
      } else {
        path.lineTo(dx, dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_ProfilePainter old) => old.a != a;
}

class _RunRow extends StatelessWidget {
  const _RunRow({required this.number, required this.run, required this.isTop, this.onTap, this.selected = false});

  final int number;
  final Segment run;
  final bool isTop;
  final VoidCallback? onTap;

  /// Shown on the map above.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final piste = run.pistes.isEmpty ? null : run.pistes.first;
    final badge = _badge(piste);
    final color = switch (run.pisteClass) {
      'blue' => AppColors.pisteBlue,
      'red' => AppColors.pisteRed,
      'black' => AppColors.pisteBlack,
      'skiroute' => const Color(0xFFEA580C),
      _ => AppColors.surface2,
    };
    return InkWell(onTap: onTap, child: Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        color: selected ? AppColors.surface2 : null,
        border: const Border(bottom: BorderSide(color: AppColors.surface2)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: run.pisteClass == 'black' ? Border.all(color: const Color(0xFF4A6A8C)) : null,
            ),
            child: Text(badge,
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Run $number${piste == null ? '' : ' · $piste'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                Text('${km(run.distanceM)} · ${metres(run.verticalM)} omlaag · ${timeOfDay(run.start)}',
                    style: const TextStyle(fontSize: 13, color: AppColors.textQuiet)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(kmh(run.topSpeedKmh),
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w700, color: isTop ? AppColors.accent : AppColors.text)),
          if (onTap != null)
            Icon(selected ? Icons.location_on : Icons.map_outlined,
                size: 18, color: selected ? AppColors.accent : AppColors.textQuiet),
        ],
      ),
    ));
  }

  /// Piste number if the name starts with one ("12 Abfahrt…"), else initials.
  static String _badge(String? piste) {
    if (piste == null || piste.isEmpty) return '–';
    final m = RegExp(r'^(?:Piste )?(\d+[a-z]?)\b').firstMatch(piste);
    if (m != null) return m.group(1)!;
    final words = piste.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }
}
