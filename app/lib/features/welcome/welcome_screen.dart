import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../config/app_theme.dart';
import '../../data/remote/group_models.dart';

/// First start: only a name, no account (design screen 1). Also used later
/// to change the name. The color is given by the group (see [assignColor]).
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, required this.onSave, this.initial});

  final Future<void> Function(Profile profile) onSave;
  final Profile? initial;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  late final _name = TextEditingController(text: widget.initial?.name ?? '');
  late final String _color = widget.initial?.color ?? profileColors.first.$1;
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
      appBar: _editing ? AppBar(title: const Text('Naam wijzigen')) : null,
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
                    // Everything in the middle of the screen: logo, "Naam", the
                    // field and straight under it the button.
                    const Spacer(),
                    if (!_editing) ...[
                      const Center(child: _Logo()),
                      const SizedBox(height: 48),
                    ],
                    Text('Naam',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .headlineLarge
                            ?.copyWith(fontWeight: FontWeight.w800, fontSize: 40, height: 1.1)),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _name,
                      maxLength: Profile.maxNameLength,
                      textAlign: TextAlign.center,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _save(),
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.text),
                      decoration: inputDecoration(hint: 'Bijvoorbeeld Leon'),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 60,
                      child: FilledButton(
                        onPressed: canSave ? _save : null,
                        child: Text(_editing ? 'Opslaan' : 'Verder: kies je skigebied'),
                      ),
                    ),
                    const Spacer(flex: 2),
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(12)),
          child: const Icon(Icons.landscape, color: AppColors.background, size: 28),
        ),
        const SizedBox(width: 12),
        const Text('SkiTracker',
            style: TextStyle(
                fontFamily: AppTheme.displayFont, fontWeight: FontWeight.w700, fontSize: 28, color: AppColors.text)),
      ],
    );
  }
}

