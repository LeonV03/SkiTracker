import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/app_colors.dart';
import '../../data/remote/group_models.dart';
import '../../data/remote/live_models.dart';
import '../../widgets/format.dart';
import '../group/group_controller.dart';
import '../group/piste_competitions_view.dart' show gold, silver, bronze;
import 'confirm_delete.dart';
import 'vacation_report.dart';

/// The vacation report: podium, totals, fun comparisons and awards. Also for a
/// running vacation ("tussenstand"). Shared as an image.
class VacationReportScreen extends StatefulWidget {
  const VacationReportScreen({
    super.key,
    required this.group,
    required this.controller,
    this.live,
    this.share,
    this.canDelete = false,
  });

  /// Shows the delete button (from the history).
  final bool canDelete;

  final Group group;
  final GroupController controller;

  /// For the piste competitions (Pistekoning); null in tests without a server.
  final LiveBackend? live;

  /// Shares the PNG; defaults to the phone's share sheet.
  final Future<void> Function(Uint8List png, String text)? share;

  @override
  State<VacationReportScreen> createState() => _VacationReportScreenState();
}

class _VacationReportScreenState extends State<VacationReportScreen> {
  final _shot = GlobalKey();
  late final Future<VacationReport?> _report = _load();
  bool _sharing = false;

  Future<VacationReport?> _load() async {
    final rows = await widget.controller.report(widget.group.id);
    if (rows == null) return null;
    var pistes = const <PisteRankRow>[];
    final live = widget.live;
    if (live != null) {
      final (from, to) = widget.group.period(DateTime.now());
      try {
        pistes = await live.pisteRanking(widget.group.id, from, to);
      } on GroupException {
        // Offline: no Pistekoning, the rest is there.
      }
    }
    return VacationReport(rows, pistes: pistes);
  }

  Future<void> _delete(BuildContext context) async {
    final g = widget.group;
    final open = !g.isClosed && g.id == widget.controller.group?.id;
    if (open) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Deze vakantie loopt nog. Sluit hem eerst af of verlaat de groep op het tabblad Groep.')));
      return;
    }
    final ok = await confirmDelete(context,
        title: '"${g.name}" verwijderen?',
        body: 'De groep en het rapport verdwijnen uit jouw geschiedenis. Voor de anderen blijft het rapport bestaan.');
    if (!ok) return;
    await widget.controller.removeFromHistory(g);
    if (context.mounted) Navigator.of(context).pop();
  }

  Future<void> _shareImage(VacationReport r) async {
    setState(() => _sharing = true);
    try {
      final boundary = _shot.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) return;
      final png = data.buffer.asUint8List();
      final text = 'Ons vakantierapport van ${widget.group.name} 🎿 ${km(r.totalKm * 1000)} samen, '
          '${metres(r.totalVerticalM)} naar beneden.';
      final share = widget.share ??
          (Uint8List bytes, String t) => SharePlus.instance.share(ShareParams(
                text: t,
                files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'vakantierapport.png')],
              ));
      await share(png, text);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Delen lukt niet. Maak anders een schermafbeelding.')));
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final (from, to) = g.period(DateTime.now());
    final shownTo = g.isClosed ? to : DateTime.now();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        title: Text(g.isClosed ? 'Vakantierapport' : 'Tussenstand'),
        actions: [
          if (widget.canDelete)
            DeleteButton(tooltip: 'Uit geschiedenis verwijderen', onPressed: () => _delete(context)),
        ],
      ),
      body: FutureBuilder<VacationReport?>(
        future: _report,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final r = snap.data;
          if (r == null) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Het rapport verschijnt als je weer bereik hebt.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft)),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              RepaintBoundary(
                key: _shot,
                child: Container(
                  color: AppColors.background,
                  padding: const EdgeInsets.all(4),
                  child: ReportCard(
                    report: r,
                    groupName: g.name,
                    period: dateRange(from, shownTo.subtract(const Duration(seconds: 1))),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                key: const Key('share-report'),
                onPressed: _sharing || r.isEmpty ? null : () => _shareImage(r),
                icon: const Icon(Icons.share),
                label: const Text('Deel als afbeelding'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The part that is shared as an image.
class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.report, required this.groupName, required this.period});

  final VacationReport report;
  final String groupName;
  final String period;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(groupName,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.text)),
        Text(period, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: AppColors.textSoft)),
        const SizedBox(height: 16),
        if (r.isEmpty)
          const Text('Nog geen runs in deze vakantie.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSoft))
        else ...[
          _Totals(report: r),
          if (r.comparisons.isNotEmpty) ...[
            const SizedBox(height: 10),
            for (final c in r.comparisons)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('✨ $c',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 14, color: AppColors.accent, fontWeight: FontWeight.w600)),
              ),
          ],
          const SizedBox(height: 18),
          if (r.podium.isNotEmpty) ...[
            const _Heading('Podium · kilometers'),
            const SizedBox(height: 8),
            _Podium(rows: r.podium),
            const SizedBox(height: 18),
          ],
          if (r.awards.isNotEmpty) ...[
            const _Heading('Prijzen'),
            const SizedBox(height: 8),
            for (final a in r.awards) _AwardTile(award: a),
            const SizedBox(height: 18),
          ],
          const _Heading('Iedereen'),
          const SizedBox(height: 6),
          _Table(rows: r.members),
        ],
        const SizedBox(height: 10),
        const Text('SkiTracker', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: AppColors.textQuiet)),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text.toUpperCase(),
      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: AppColors.textQuiet));
}

class _Totals extends StatelessWidget {
  const _Totals({required this.report});

  final VacationReport report;

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
            child: Column(children: [
              Text(value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.text)),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: AppColors.textSoft)),
            ]),
          ),
        );
    return Row(children: [
      tile('samen geskied', km(report.totalKm * 1000)),
      const SizedBox(width: 8),
      tile('naar beneden', metres(report.totalVerticalM)),
      const SizedBox(width: 8),
      tile(report.days == 1 ? 'dag' : 'dagen', '${report.days}'),
    ]);
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.rows});

  final List<ReportRow> rows;

  @override
  Widget build(BuildContext context) {
    // Classic order: 2 – 1 – 3, the winner highest.
    const heights = [110.0, 80.0, 60.0];
    const medals = [gold, silver, bronze];
    final order = [if (rows.length > 1) 1, 0, if (rows.length > 2) 2];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final i in order)
          Expanded(
            child: Column(
              children: [
                Text(rows[i].name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text)),
                Text(km(rows[i].distanceKm * 1000), style: const TextStyle(fontSize: 12, color: AppColors.textSoft)),
                const SizedBox(height: 4),
                Container(
                  height: heights[i],
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: medals[i].withValues(alpha: 0.9),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                    border: Border(top: BorderSide(color: colorFromHex(rows[i].color), width: 5)),
                  ),
                  alignment: Alignment.center,
                  child: Text('${i + 1}',
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: AppColors.background)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AwardTile extends StatelessWidget {
  const _AwardTile({required this.award});

  final Award award;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: colorFromHex(award.winner.color), width: 4)),
      ),
      child: Row(
        children: [
          Text(award.emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(award.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: gold)),
                Text(award.why, style: const TextStyle(fontSize: 12, color: AppColors.textQuiet)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(award.winner.name,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.text)),
              Text(award.value, style: const TextStyle(fontSize: 13, color: AppColors.textSoft)),
            ],
          ),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.rows});

  final List<ReportRow> rows;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontSize: 12, color: AppColors.textQuiet, fontWeight: FontWeight.w600);
    const cell = TextStyle(fontSize: 14, color: AppColors.text);
    return Table(
      columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(1.3), 2: FlexColumnWidth(1), 3: FlexColumnWidth(1.3)},
      children: [
        const TableRow(children: [
          Text('Naam', style: head),
          Text('Km', style: head, textAlign: TextAlign.right),
          Text('Runs', style: head, textAlign: TextAlign.right),
          Text('Top', style: head, textAlign: TextAlign.right),
        ]),
        for (final m in rows)
          TableRow(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(color: colorFromHex(m.color), shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Expanded(child: Text(m.name, style: cell, overflow: TextOverflow.ellipsis)),
              ]),
            ),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(m.distanceKm.toStringAsFixed(1).replaceAll('.', ','), style: cell, textAlign: TextAlign.right)),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text('${m.runs}', style: cell, textAlign: TextAlign.right)),
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(kmh(m.topSpeedKmh), style: cell, textAlign: TextAlign.right)),
          ]),
      ],
    );
  }
}
