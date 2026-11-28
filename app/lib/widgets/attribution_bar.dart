import 'package:material_ui/material_ui.dart';

/// Always-visible map credits (CLAUDE.md: OSM, Protomaps and Mapterhorn must show).
class AttributionBar extends StatelessWidget {
  const AttributionBar({super.key, required this.text});

  final String text;

  static const sources = [
    ('OpenStreetMap-bijdragers', 'Pistes, liften, hutten en basiskaart · ODbL',
        'https://www.openstreetmap.org/copyright'),
    ('Protomaps', 'Basiskaart (vector tiles)', 'https://protomaps.com'),
    ('Mapterhorn', 'Reliëf (hoogtedata)', 'https://mapterhorn.com/attribution'),
  ];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Bronvermelding: $text',
      child: GestureDetector(
        onTap: () => _showSources(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xD9FFFFFF),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 11, color: Color(0xFF1F2937), height: 1.2),
          ),
        ),
      ),
    );
  }

  void _showSources(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Bronnen', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              for (final (name, what, url) in sources)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('© $name', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(what),
                      SelectableText(url, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
