import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../data/local/dev_options.dart';
import 'areas_controller.dart';

/// "Skigebieden": choose an area, download it at home, use it offline.
class AreasScreen extends StatefulWidget {
  const AreasScreen({super.key, required this.controller, required this.onOpenMap, this.dev});

  final AreasController controller;
  final ValueChanged<String> onOpenMap;

  /// Version number at the bottom; 7 taps turn the hidden Testrit on or off.
  final DevOptions? dev;

  @override
  State<AreasScreen> createState() => _AreasScreenState();
}

class _AreasScreenState extends State<AreasScreen> {
  String _query = '';
  int _taps = 0;
  DateTime? _lastTap;

  Future<void> _onVersionTap() async {
    final dev = widget.dev;
    if (dev == null) return;
    final now = DateTime.now();
    final last = _lastTap;
    _taps = (last != null && now.difference(last) < const Duration(seconds: 2)) ? _taps + 1 : 1;
    _lastTap = now;
    if (_taps < DevOptions.tapsNeeded) return;
    _taps = 0;
    final on = await dev.toggleTestRide();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          content: Text(on ? 'Testrit staat aan: de knop staat onder Start opname.' : 'Testrit staat uit.')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final q = _query.trim().toLowerCase();
        final areas = c.areas.where((a) {
          if (q.isEmpty) return true;
          final places = a.info?.places ?? const [];
          return a.name.toLowerCase().contains(q) ||
              places.any((p) => p.toLowerCase().contains(q));
        }).toList();
        final regions = <String, List<AreaState>>{};
        for (final a in areas) {
          regions.putIfAbsent(a.info?.region ?? 'Gedownload', () => []).add(a);
        }

        return SafeArea(
          bottom: false,
          child: RefreshIndicator(
            onRefresh: c.load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
              children: [
                Text('Skigebieden',
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                  c.worksOffline
                      ? 'Download thuis op wifi. Daarna werkt de kaart helemaal offline.'
                      : 'Testversie in de browser: de kaart komt van serve.py en werkt niet offline.',
                  style: const TextStyle(fontSize: 15, height: 1.45, color: AppColors.textSoft),
                ),
                const SizedBox(height: 14),
                _SearchField(onChanged: (v) => setState(() => _query = v)),
                if (c.offlineList) ...[
                  const SizedBox(height: 12),
                  const _Notice('Geen verbinding: dit is de lijst van de laatste keer.'),
                ],
                if (c.listError != null) ...[
                  const SizedBox(height: 12),
                  _Notice(c.listError!),
                ],
                if (c.loading && areas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                if (!c.loading && areas.isEmpty && c.listError == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(q.isEmpty ? 'Geen gebieden gevonden.' : 'Geen gebied gevonden voor "$_query".',
                        style: const TextStyle(color: AppColors.textSoft)),
                  ),
                for (final entry in regions.entries) ...[
                  const SizedBox(height: 18),
                  Text(entry.key.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.6,
                          color: AppColors.textQuiet)),
                  for (final area in entry.value) ...[
                    const SizedBox(height: 12),
                    AreaCard(
                      area: area,
                      worksOffline: c.worksOffline,
                      onDownload: () => c.download(area.info!),
                      onCancel: () => c.cancel(area.id),
                      onOpen: () => widget.onOpenMap(area.id),
                      onRemove: () => _confirmRemove(context, area),
                    ),
                  ],
                ],
                if (widget.dev != null) ...[
                  const SizedBox(height: 32),
                  Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _onVersionTap,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          'SkiTracker ${widget.dev!.version ?? ''}'.trim(),
                          style: const TextStyle(fontSize: 12, color: AppColors.textQuiet),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmRemove(BuildContext context, AreaState area) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${area.name} verwijderen?'),
        content: const Text('De kaart staat daarna niet meer op je telefoon. '
            'Je kunt hem later opnieuw downloaden.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuleren')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Verwijderen')),
        ],
      ),
    );
    if (ok == true) await widget.controller.remove(area.id);
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      style: const TextStyle(fontSize: 16, color: AppColors.text),
      decoration: InputDecoration(
        hintText: 'Zoek een gebied',
        hintStyle: const TextStyle(color: AppColors.textQuiet),
        prefixIcon: const Icon(Icons.search, color: AppColors.textQuiet),
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.accent),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.wifi_off, size: 18, color: AppColors.textSoft),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(color: AppColors.textSoft))),
        ],
      ),
    );
  }
}

/// One area in the list. Layout per state follows the design.
class AreaCard extends StatelessWidget {
  const AreaCard({
    super.key,
    required this.area,
    required this.worksOffline,
    required this.onDownload,
    required this.onCancel,
    required this.onOpen,
    required this.onRemove,
  });

  final AreaState area;
  final bool worksOffline;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final places = (area.info?.places ?? const []).join(' · ');
    final ready = area.phase == AreaPhase.ready || area.phase == AreaPhase.updateAvailable;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: ready ? AppColors.accent : AppColors.border,
          width: ready ? 2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(area.name,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(_subtitle(places),
                        style: TextStyle(
                            fontSize: 14,
                            color: area.phase == AreaPhase.failed
                                ? const Color(0xFFFCA5A5)
                                : AppColors.textSoft)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _trailing(),
            ],
          ),
          if (area.phase == AreaPhase.downloading) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: area.progress,
                minHeight: 8,
                backgroundColor: AppColors.surface2,
                color: AppColors.accent,
                semanticsLabel: 'Downloadvoortgang',
              ),
            ),
          ],
          if (ready) ...[
            const SizedBox(height: 14),
            const Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [_Chip('Pistes'), _Chip('Liften'), _Chip('Hutten'), _Chip('Kaart')],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onOpen,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Open kaart'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: area.phase == AreaPhase.updateAvailable ? onDownload : onRemove,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: const Color(0xFFD8E6F1),
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(area.phase == AreaPhase.updateAvailable ? 'Bijwerken' : 'Verwijderen'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _subtitle(String places) {
    switch (area.phase) {
      case AreaPhase.downloading:
        return 'Bezig met downloaden… ${(area.progress * 100).round()}%';
      case AreaPhase.failed:
        return area.error ?? 'Download mislukt.';
      case AreaPhase.notDownloaded:
        final size = area.info?.sizeMb ?? 0;
        final mb = size >= 10 ? size.round().toString() : size.toStringAsFixed(1);
        return [if (places.isNotEmpty) places, '$mb MB'].join(' · ');
      case AreaPhase.updateAvailable:
        return 'Nieuwe versie beschikbaar · $places';
      case AreaPhase.ready:
        return places;
    }
  }

  Widget _trailing() {
    switch (area.phase) {
      case AreaPhase.downloading:
        return _RoundButton(
            icon: Icons.close, label: 'Download stoppen', onPressed: onCancel, color: const Color(0xFFD8E6F1));
      case AreaPhase.notDownloaded:
        return _RoundButton(
            icon: Icons.download, label: '${area.name} downloaden', onPressed: onDownload);
      case AreaPhase.failed:
        return _RoundButton(icon: Icons.refresh, label: 'Opnieuw downloaden', onPressed: onDownload);
      case AreaPhase.ready:
      case AreaPhase.updateAvailable:
        return _ReadyBadge(worksOffline: worksOffline);
    }
  }
}

class _ReadyBadge extends StatelessWidget {
  const _ReadyBadge({required this.worksOffline});

  final bool worksOffline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.goodBackground,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check, size: 14, color: AppColors.good),
          const SizedBox(width: 6),
          Text(worksOffline ? 'Offline klaar' : 'Klaar (online)',
              style: const TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.good)),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: const TextStyle(fontSize: 13, color: Color(0xFFD8E6F1))),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color = AppColors.accent,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: AppTheme.minTapTarget,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, size: 20),
        color: color,
        style: IconButton.styleFrom(backgroundColor: AppColors.surface2),
      ),
    );
  }
}
