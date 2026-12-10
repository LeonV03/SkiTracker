import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../tracking/device/battery_watch.dart';
import '../../tracking/recorder.dart';
import '../../widgets/format.dart';
import 'recording_notification.dart';

/// Panel under the map: speed, where you are, recording time and day totals.
class LivePanel extends StatefulWidget {
  const LivePanel({
    super.key,
    required this.recorder,
    required this.onStart,
    this.onStartTestRide,
    this.battery,
    DateTime Function()? now,
  }) : now = now ?? DateTime.now;

  final Recorder recorder;

  /// Battery level and how long it lasts; null when unknown (web, tests).
  final BatteryWatch? battery;
  final DateTime Function() now;

  /// Start a new recording or resume a paused one.
  final VoidCallback onStart;

  /// Start a test ride: all distance counts (to try the app off the slopes).
  final VoidCallback? onStartTestRide;

  @override
  State<LivePanel> createState() => _LivePanelState();
}

class _LivePanelState extends State<LivePanel> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    // Only the clock needs a redraw every second; the rest follows the recorder.
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (widget.recorder.state == RecorderState.recording && mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.recorder, if (widget.battery != null) widget.battery!]),
      builder: (context, _) {
        final r = widget.recorder;
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: r.state == RecorderState.idle ? _idle(r) : _active(r),
        );
      },
    );
  }

  Widget _idle(Recorder r) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r.replayFinished)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Text('Testdag afgespeeld. Bekijk het resultaat bij Dag.',
                style: TextStyle(color: AppColors.textSoft)),
          ),
        FilledButton.icon(
          onPressed: widget.onStart,
          icon: const Icon(Icons.fiber_manual_record, color: AppColors.recording),
          label: const Text('Start opname'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(AppTheme.largeTapTarget)),
        ),
        if (widget.onStartTestRide != null)
          TextButton(
            onPressed: widget.onStartTestRide,
            child: const Text('Testrit (alle afstand telt)'),
          ),
      ],
    );
  }

  Widget _active(Recorder r) {
    final recording = r.state == RecorderState.recording;
    final s = r.stats;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        recording ? r.speedKmh.round().toString() : '–',
                        style: const TextStyle(
                            fontFamily: AppTheme.displayFont,
                            fontSize: 44,
                            fontWeight: FontWeight.w700,
                            height: 1,
                            color: AppColors.text),
                      ),
                      const SizedBox(width: 6),
                      const Text('km/u', style: TextStyle(fontSize: 16, color: AppColors.textSoft)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(whereLabel(r),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: AppColors.textSoft)),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: recording ? AppColors.recording : AppColors.textQuiet,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(clock(r.elapsed),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text)),
                const SizedBox(width: 10),
                if (recording)
                  _RoundAction(icon: Icons.pause, label: 'Opname pauzeren', onPressed: r.pause)
                else ...[
                  _RoundAction(icon: Icons.play_arrow, label: 'Opname hervatten', onPressed: widget.onStart),
                  const SizedBox(width: 8),
                  _RoundAction(icon: Icons.stop, label: 'Opname stoppen', onPressed: () => _confirmStop(r)),
                ],
              ],
            ),
          ],
        ),
        if (r.isReplay)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Testmodus: GPX wordt afgespeeld',
                style: TextStyle(fontSize: 12, color: Color(0xFFFACC15))),
          ),
        if (r.testRide && !r.isReplay)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('Testrit: alle afstand telt, ook vlak en bergop',
                style: TextStyle(fontSize: 12, color: Color(0xFFFACC15))),
          ),
        if (r.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(r.error!, style: const TextStyle(fontSize: 12, color: Color(0xFFFCA5A5))),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: _Tile('Topsnelheid', kmh(s.topSpeedKmh))),
            const SizedBox(width: 10),
            Expanded(
                child: r.testRide
                    ? _Tile('Afstand', km(s.skiDistanceM))
                    : _Tile('Omlaag', metres(s.verticalDownM))),
            const SizedBox(width: 10),
            Expanded(child: _Tile('Runs', '${s.runs}')),
          ],
        ),
        ?_battery(),
      ],
    );
  }

  Widget? _battery() {
    final b = widget.battery;
    final p = b?.percent;
    if (b == null || p == null) return null;
    final label = batteryLabel(p, b.emptyAt, now: widget.now());
    final color = label.low ? const Color(0xFFFB923C) : AppColors.textQuiet;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.battery_std, size: 16, color: color),
          const SizedBox(width: 4),
          Expanded(child: Text(label.text, style: TextStyle(fontSize: 12, color: color))),
        ],
      ),
    );
  }

  Future<void> _confirmStop(Recorder r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Opname stoppen?'),
        content: const Text('Je dag blijft bewaard. Een nieuwe opname begint een nieuwe dag.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuleren')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Stoppen')),
        ],
      ),
    );
    if (ok == true) await r.stop();
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Shrinks instead of breaking a word ("Topsnelh-eid") with large text.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12, color: AppColors.textQuiet)),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.text)),
          ),
        ],
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 52,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, size: 22),
        color: AppColors.text,
        style: IconButton.styleFrom(backgroundColor: AppColors.surface2),
      ),
    );
  }
}
