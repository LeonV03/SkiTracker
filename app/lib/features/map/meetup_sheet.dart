import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/remote/live_models.dart';
import '../group/meetups_controller.dart';
import 'map_legend.dart' show meetupColor;

/// Default time: the next half hour, at least 15 minutes from now.
DateTime defaultMeetupTime(DateTime now) {
  final soon = now.add(const Duration(minutes: 15));
  final extra = (30 - soon.minute % 30) % 30;
  return DateTime(soon.year, soon.month, soon.day, soon.hour, soon.minute + extra);
}

/// A time of day in the future: earlier than now means tomorrow.
DateTime meetupAt(TimeOfDay t, DateTime now) {
  final today = DateTime(now.year, now.month, now.day, t.hour, t.minute);
  return today.isBefore(now.subtract(const Duration(minutes: 5))) ? today.add(const Duration(days: 1)) : today;
}

/// "Afspreekpunt hier": place name (nearest hut filled in), time and a note.
class NewMeetupSheet extends StatefulWidget {
  const NewMeetupSheet({
    super.key,
    required this.controller,
    required this.lat,
    required this.lon,
    this.suggestedPlace,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final MeetupsController controller;
  final double lat;
  final double lon;
  final String? suggestedPlace;
  final DateTime Function() _now;

  @override
  State<NewMeetupSheet> createState() => _NewMeetupSheetState();
}

class _NewMeetupSheetState extends State<NewMeetupSheet> {
  late final _place = TextEditingController(text: widget.suggestedPlace ?? '');
  final _note = TextEditingController();
  late DateTime _at = defaultMeetupTime(widget._now());
  bool _saving = false;

  @override
  void dispose() {
    _place.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
      helpText: 'Hoe laat?',
      cancelText: 'Annuleren',
      confirmText: 'Kies',
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (t != null) setState(() => _at = meetupAt(t, widget._now()));
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.controller.create(
      lat: widget.lat,
      lon: widget.lon,
      place: _place.text,
      meetAt: _at,
      note: _note.text,
    );
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          children: [
            Row(
              children: [
                const Icon(Icons.location_on, color: meetupColor),
                const SizedBox(width: 8),
                Text('Afspreekpunt', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 4),
            const Text('De hele groep ziet het op de kaart. Zonder bereik wordt het later verstuurd.',
                style: TextStyle(fontSize: 13, color: AppColors.textQuiet)),
            const SizedBox(height: 16),
            TextField(
              controller: _place,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Waar', hintText: 'Bijv. Birkhahnalm of bovenstation'),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text(meetupWhen(_at, widget._now())),
              subtitle: const Text('Tik om de tijd te kiezen'),
              onTap: _pickTime,
            ),
            TextField(
              controller: _note,
              maxLength: 120,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Opmerking (mag leeg)', hintText: 'Bijv. lunch, of bij de ingang'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.send),
              label: const Text('Delen met de groep'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Details of a meetup, with "Toon op kaart" and "Weghalen".
class MeetupDetailsSheet extends StatelessWidget {
  const MeetupDetailsSheet({super.key, required this.meetup, required this.onRemove, this.onShow, required this.now});

  final Meetup meetup;
  final VoidCallback onRemove;
  final VoidCallback? onShow;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.location_on, color: meetupColor),
                const SizedBox(width: 8),
                Expanded(child: Text(meetup.place, style: Theme.of(context).textTheme.titleLarge)),
              ],
            ),
            const SizedBox(height: 6),
            Text(meetupWhen(meetup.meetAt, now),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: AppColors.accent)),
            if (meetup.note != null) ...[
              const SizedBox(height: 6),
              Text(meetup.note!, style: const TextStyle(fontSize: 15, color: AppColors.textSoft)),
            ],
            const SizedBox(height: 16),
            if (onShow != null)
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onShow!();
                },
                icon: const Icon(Icons.map_outlined),
                label: const Text('Toon op de kaart'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                onRemove();
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Afspraak weghalen'),
              style: TextButton.styleFrom(foregroundColor: AppColors.textQuiet, minimumSize: const Size.fromHeight(48)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The next meetup as a chip ("Vandaag 12:30 · Birkhahnalm").
class MeetupChip extends StatelessWidget {
  const MeetupChip({super.key, required this.meetup, required this.now, required this.onTap});

  final Meetup meetup;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on, size: 18, color: meetupColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text('${meetupWhen(meetup.meetAt, now)} · ${meetup.place}',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
