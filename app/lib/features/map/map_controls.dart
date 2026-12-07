import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';

/// Round button on the map.
class MapButton extends StatelessWidget {
  const MapButton({super.key, required this.icon, required this.label, required this.onPressed, this.child});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  /// Replaces the icon (the rotating compass needle).
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: child ?? Icon(icon, size: 20),
        color: AppColors.text,
        style: IconButton.styleFrom(backgroundColor: AppColors.background),
      ),
    );
  }
}

/// The buttons at the top right of a map, one under the other: layers,
/// legend, and a compass that only shows when the map is turned or tilted.
class MapButtonColumn extends StatelessWidget {
  const MapButtonColumn({
    super.key,
    required this.bearing,
    required this.tilt,
    required this.onLegend,
    required this.onNorth,
    this.onLayers,
    this.onMeetup,
    this.onEmergency,
    this.picking = false,
  });

  final double bearing;
  final double tilt;
  final VoidCallback? onLayers;

  /// Plan a meetup: the next tap on the map picks the place.
  final VoidCallback? onMeetup;

  /// True while waiting for that tap (the button is highlighted).
  final bool picking;

  /// Emergency numbers; a red button at the top so it is always found.
  final VoidCallback? onEmergency;
  final VoidCallback onLegend;
  final VoidCallback onNorth;

  bool get _turned => bearing.abs() > 1 && (360 - bearing).abs() > 1 || tilt > 1;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (onEmergency != null) ...[
          SizedBox.square(
            dimension: 44,
            child: IconButton(
              onPressed: onEmergency,
              tooltip: 'Noodnummers',
              icon: const Icon(Icons.sos, size: 22),
              color: Colors.white,
              style: IconButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (onLayers != null) ...[
          MapButton(icon: Icons.layers_outlined, label: 'Kaartlagen', onPressed: onLayers!),
          const SizedBox(height: 10),
        ],
        MapButton(icon: Icons.info_outline, label: 'Legenda', onPressed: onLegend),
        if (onMeetup != null) ...[
          const SizedBox(height: 10),
          MapButton(
            icon: Icons.add_location_alt_outlined,
            label: 'Pin zetten voor een afspreekpunt',
            onPressed: onMeetup!,
            child: Icon(picking ? Icons.location_on : Icons.add_location_alt_outlined,
                size: 22, color: picking ? const Color(0xFFE11D48) : null),
          ),
        ],
        if (_turned) ...[
          const SizedBox(height: 10),
          MapButton(
            icon: Icons.navigation,
            label: 'Noorden boven',
            onPressed: onNorth,
            child: Transform.rotate(
              angle: -bearing * math.pi / 180,
              child: const Icon(Icons.navigation, size: 20, color: Color(0xFFF87171)),
            ),
          ),
        ],
      ],
    );
  }
}
