import 'package:material_ui/material_ui.dart';

/// "Weet je het zeker?" before deleting; true only when confirmed.
Future<bool> confirmDelete(BuildContext context, {required String title, required String body}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text('$body\n\nWeet je het zeker?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuleren')),
        FilledButton(
          key: const Key('confirm-delete'),
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
          child: const Text('Verwijderen'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// The trash button at the top right of a day or group.
class DeleteButton extends StatelessWidget {
  const DeleteButton({super.key, required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        key: const Key('delete'),
        tooltip: tooltip,
        icon: const Icon(Icons.delete_outline),
        onPressed: onPressed,
      );
}
