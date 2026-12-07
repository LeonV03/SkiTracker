import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_models.dart';

const emergencyRed = Color(0xFFDC2626);

/// Opens the phone app with the number filled in; false when that failed.
typedef DialHandler = Future<bool> Function(String number);

Future<bool> dialNumber(String number) async {
  try {
    return await launchUrl(Uri(scheme: 'tel', path: number.replaceAll(' ', '')));
  } catch (_) {
    return false;
  }
}

/// "Noodnummers": the numbers of this ski area, biggest first. Works offline:
/// the numbers come from the downloaded area package.
class EmergencySheet extends StatelessWidget {
  const EmergencySheet({
    super.key,
    required this.areaName,
    required this.numbers,
    this.lifts = const [],
    this.dial = dialNumber,
  });

  final String areaName;
  final List<EmergencyNumber> numbers;

  /// Lift staff and ticket offices, under the emergency numbers.
  final List<EmergencyNumber> lifts;
  final DialHandler dial;

  static Future<void> show(BuildContext context, AreaManifest manifest) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    builder: (_) => EmergencySheet(
      areaName: manifest.name,
      numbers: EmergencyNumber.forArea(manifest.emergency),
      lifts: EmergencyNumber.liftsOf(manifest.emergency),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.emergency, color: emergencyRed, size: 26),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Noodnummers',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(color: AppColors.text),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(areaName, style: const TextStyle(color: AppColors.textQuiet)),
            const SizedBox(height: 14),
            for (final (i, n) in numbers.indexed) ...[
              _NumberTile(entry: n, primary: i == 0, dial: dial),
              const SizedBox(height: 10),
            ],
            const Text(
              'Zeg waar je bent: pistenummer, lift of hut. Blijf bij de gewonde en zet je ski\'s gekruist boven hem in de sneeuw.',
              style: TextStyle(color: AppColors.textSoft, fontSize: 13),
            ),
            if (lifts.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Liftpersoneel en kassa',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.text),
              ),
              const Text(
                'Geen noodgeval: een vraag over een lift, een verloren skipas of iemand kwijt. Bij een ongeluk altijd 144.',
                style: TextStyle(color: AppColors.textQuiet, fontSize: 12.5),
              ),
              const SizedBox(height: 10),
              for (final n in lifts) ...[
                _NumberTile(entry: n, primary: false, small: true, dial: dial),
                const SizedBox(height: 8),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _NumberTile extends StatelessWidget {
  const _NumberTile({required this.entry, required this.primary, required this.dial, this.small = false});

  final EmergencyNumber entry;
  final bool primary;

  /// Long phone numbers (lifts): number under the name, smaller.
  final bool small;
  final DialHandler dial;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: primary ? emergencyRed : AppColors.surface2,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final ok = await dial(entry.number);
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(SnackBar(content: Text('Bellen lukt niet vanaf dit apparaat. Bel zelf ${entry.number}.')));
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: small
              ? Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.label,
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text, fontSize: 14),
                          ),
                          Text(
                            entry.number,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.accent),
                          ),
                          if (entry.note != null)
                            Text(entry.note!, style: const TextStyle(fontSize: 12, color: AppColors.textSoft)),
                        ],
                      ),
                    ),
                    const Icon(Icons.call, color: AppColors.text),
                  ],
                )
              : Row(
                  children: [
                    Text(
                      entry.number,
                      style: TextStyle(fontSize: primary ? 34 : 26, fontWeight: FontWeight.w800, color: AppColors.text),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.label,
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.text, fontSize: 15),
                          ),
                          if (entry.note != null)
                            Text(
                              entry.note!,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: primary ? const Color(0xFFFEE2E2) : AppColors.textSoft,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.call, color: AppColors.text),
                  ],
                ),
        ),
      ),
    );
  }
}
