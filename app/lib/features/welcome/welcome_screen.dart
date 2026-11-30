import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../data/remote/group_models.dart';

/// First start: name and color, no account (design screen 1).
/// Also used later to change name or color.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onSave, this.initial});

  final Future<void> Function(Profile profile) onSave;
  final Profile? initial;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late String _color = widget.initial?.color ?? profileColors.first.$1;
  bool _saving = false;

  bool get _editing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty || _saving) return;
    setState(() => _saving = true);
    try {
      await widget.onSave(Profile(name: name, color: _color));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _name.text.trim().isNotEmpty && !_saving;
    return Scaffold(
      appBar: _editing ? AppBar(title: const Text('Naam en kleur')) : null,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, _editing ? 8 : 40, 24, 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - (_editing ? 32 : 64)),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!_editing) ...[
                      const _Logo(),
                      const SizedBox(height: 28),
                      Text('Geen account nodig',
                          style: Theme.of(context)
                              .textTheme
                              .headlineLarge
                              ?.copyWith(fontWeight: FontWeight.w700, fontSize: 34, height: 1.1)),
                      const SizedBox(height: 10),
                      const Text('Deze telefoon is je account. Kies een naam en een kleur, en je kunt de berg op.',
                          style: TextStyle(fontSize: 16, height: 1.5, color: AppColors.textSoft)),
                      const SizedBox(height: 28),
                    ],
                    const Text('Je naam in de groep',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSoft)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _name,
                      maxLength: Profile.maxNameLength,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      style: const TextStyle(fontSize: 18, color: AppColors.text),
                      decoration: inputDecoration(hint: 'Bijvoorbeeld Leon'),
                    ),
                    const SizedBox(height: 16),
                    const Text('Je kleur op de kaart',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textSoft)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final (hex, label) in profileColors)
                          _Swatch(
                            color: colorFromHex(hex),
                            label: label,
                            selected: hex == _color,
                            onTap: () => setState(() => _color = hex),
                          ),
                      ],
                    ),
                    if (!_editing) ...[
                      const SizedBox(height: 28),
                      const _OfflineNote(),
                    ],
                    const Spacer(),
                    const SizedBox(height: 24),
                    SizedBox(
                      height: 60,
                      child: FilledButton(
                        onPressed: canSave ? _save : null,
                        child: Text(_editing ? 'Opslaan' : 'Verder: kies je skigebied'),
                      ),
                    ),
                    if (!_editing) ...[
                      const SizedBox(height: 12),
                      const Text('Om op te nemen met je scherm uit vraagt Android straks om locatie "Altijd toestaan".',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, height: 1.45, color: AppColors.textQuiet)),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text field style from the design: 56 px high, rounded, dark surface.
InputDecoration inputDecoration({String? hint}) => InputDecoration(
      hintText: hint,
      counterText: '',
      hintStyle: const TextStyle(color: AppColors.textQuiet),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.accent, width: 2),
      ),
    );

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Icons.landscape, color: AppColors.background, size: 24),
        ),
        const SizedBox(width: 10),
        const Text('SkiTracker',
            style: TextStyle(
                fontFamily: AppTheme.displayFont, fontWeight: FontWeight.w700, fontSize: 22, color: AppColors.text)),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color, required this.label, required this.selected, required this.onTap});

  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 28,
        child: Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: selected ? AppColors.text : Colors.transparent, width: 3),
          ),
          child: selected ? const Icon(Icons.check, color: AppColors.background, size: 22) : null,
        ),
      ),
    );
  }
}

class _OfflineNote extends StatelessWidget {
  const _OfflineNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.wifi_off, color: AppColors.accent),
          SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Werkt zonder bereik',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.text)),
                SizedBox(height: 4),
                Text('Alles wordt op je telefoon bewaard. Je groep krijgt je runs vanzelf zodra er weer bereik is.',
                    style: TextStyle(fontSize: 14, height: 1.45, color: AppColors.textSoft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
