import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/remote/group_models.dart';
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

/// "Pin zetten": the text shown with the pin (nearest hut filled in) and a time.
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
  late DateTime _at = defaultMeetupTime(widget._now());
  bool _saving = false;

  @override
  void dispose() {
    _place.dispose();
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
                Text('Pin zetten', style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 4),
            const Text('De pin komt met deze tekst op de kaart, ook bij je groep.',
                style: TextStyle(fontSize: 13, color: AppColors.textQuiet)),
            const SizedBox(height: 16),
            TextField(
              controller: _place,
              autofocus: widget.suggestedPlace == null,
              maxLength: 60,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Tekst bij de pin',
                hintText: 'Bijv. Lunch bij Birkhahnalm',
              ),
            ),
            const SizedBox(height: 4),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.schedule),
              title: Text(meetupWhen(_at, widget._now())),
              subtitle: const Text('Tijd van de afspraak · tik om te wijzigen'),
              onTap: _pickTime,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _saving || _place.text.trim().isEmpty ? null : _save,
              icon: const Icon(Icons.location_on),
              label: const Text('Pin zetten'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Details of a meetup, who has seen it, "Toon op kaart" and "Weghalen".
class MeetupDetailsSheet extends StatelessWidget {
  const MeetupDetailsSheet({
    super.key,
    required this.meetup,
    required this.onRemove,
    this.onShow,
    required this.now,
    this.seen = const [],
    this.onSeen,
  });

  final Meetup meetup;
  final VoidCallback onRemove;
  final VoidCallback? onShow;
  final DateTime now;

  /// The group with ✓ or not (see MeetupsController.seenList).
  final List<({GroupMember member, bool seen})> seen;

  /// Set when I have not confirmed yet: shows the "Gezien" button.
  final VoidCallback? onSeen;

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
            if (seen.isNotEmpty) ...[
              const SizedBox(height: 14),
              SeenChecklist(seen: seen),
            ],
            const SizedBox(height: 16),
            if (onSeen != null) ...[
              SeenButton(onPressed: () {
                Navigator.of(context).pop();
                onSeen!();
              }),
              const SizedBox(height: 8),
            ],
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

/// Orange of the "Gezien" banner: stands out from the dark app and the map.
const seenAlertColor = Color(0xFFF97316);

/// "3 van 5 gezien".
String seenCount(List<({GroupMember member, bool seen})> seen) =>
    '${seen.where((s) => s.seen).length} van ${seen.length} gezien';

/// Each member with a green ✓ or an orange "nog niet".
class SeenChecklist extends StatelessWidget {
  const SeenChecklist({super.key, required this.seen});

  final List<({GroupMember member, bool seen})> seen;

  @override
  Widget build(BuildContext context) {
    final all = seen.every((s) => s.seen);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: all ? AppColors.good : seenAlertColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(all ? 'Iedereen heeft het gezien' : seenCount(seen),
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15, color: all ? AppColors.good : seenAlertColor)),
          const SizedBox(height: 6),
          for (final s in seen)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: colorFromHex(s.member.color),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(s.member.name,
                        style: const TextStyle(fontSize: 15, color: AppColors.text), overflow: TextOverflow.ellipsis),
                  ),
                  if (s.seen)
                    const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.check_circle, color: AppColors.good, size: 20),
                      SizedBox(width: 4),
                      Text('Gezien', style: TextStyle(color: AppColors.good, fontWeight: FontWeight.w600)),
                    ])
                  else
                    const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.hourglass_top, color: seenAlertColor, size: 20),
                      SizedBox(width: 4),
                      Text('Nog niet', style: TextStyle(color: seenAlertColor, fontWeight: FontWeight.w600)),
                    ]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The big "Gezien ✓" button.
class SeenButton extends StatelessWidget {
  const SeenButton({super.key, required this.onPressed, this.dark = false});

  final VoidCallback onPressed;

  /// On the orange banner: a dark button.
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      key: const Key('meetup-seen'),
      onPressed: onPressed,
      icon: const Icon(Icons.check, size: 24),
      label: const Text('Gezien', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: dark ? AppColors.background : seenAlertColor,
        foregroundColor: Colors.white,
      ),
    );
  }
}

/// A new meetup from someone else. Sits at the top of every screen until
/// "Gezien" is tapped: it cannot be swiped away or closed.
class MeetupSeenBanner extends StatelessWidget {
  const MeetupSeenBanner({
    super.key,
    required this.meetup,
    required this.byName,
    required this.now,
    required this.onSeen,
    this.onShowMap,
    this.more = 0,
  });

  final Meetup meetup;
  final String byName;
  final DateTime now;
  final VoidCallback onSeen;
  final VoidCallback? onShowMap;

  /// Other unconfirmed meetups after this one.
  final int more;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: seenAlertColor,
      elevation: 8,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign, color: Colors.white, size: 28),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    more > 0 ? 'Nieuw afspreekpunt (nog ${more + 1})' : 'Nieuw afspreekpunt',
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(meetup.place,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w900)),
            Text(
              [meetupWhen(meetup.meetAt, now), 'van $byName', ?meetup.note].join(' · '),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: SeenButton(onPressed: onSeen, dark: true)),
                if (onShowMap != null) ...[
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 52,
                    child: OutlinedButton.icon(
                      onPressed: onShowMap,
                      icon: const Icon(Icons.map_outlined),
                      label: const Text('Kaart'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
