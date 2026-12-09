import 'package:material_ui/material_ui.dart';

import '../config/app_colors.dart';

enum AppTab { map, day, group, history, areas }

/// Bottom menu from the design: Kaart, Dag, Groep, Gebieden. 72 px, glove-friendly.
class AppNavBar extends StatelessWidget {
  const AppNavBar({super.key, required this.current, required this.onSelect});

  final AppTab current;
  final ValueChanged<AppTab> onSelect;

  static const _items = [
    (AppTab.map, Icons.map_outlined, 'Kaart'),
    (AppTab.day, Icons.bar_chart, 'Dag'),
    (AppTab.group, Icons.group_outlined, 'Groep'),
    // Short label: "Geschiedenis" did not fit between Groep and Gebieden.
    (AppTab.history, Icons.history, 'Historie'),
    (AppTab.areas, Icons.download_outlined, 'Gebieden'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF0D2138),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              for (final (tab, icon, label) in _items)
                Expanded(
                  child: Semantics(
                    selected: tab == current,
                    button: true,
                    label: label,
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () => onSelect(tab),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(icon,
                              size: 24,
                              color: tab == current ? AppColors.accent : AppColors.textQuiet),
                          const SizedBox(height: 4),
                          // Always a gap between the labels: a long one
                          // ("Geschiedenis") shrinks instead of touching the next.
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: tab == current ? FontWeight.w700 : FontWeight.w600,
                                  color: tab == current ? AppColors.accent : AppColors.textQuiet,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
