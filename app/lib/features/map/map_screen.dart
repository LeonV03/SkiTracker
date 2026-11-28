import 'dart:math' show Point;

import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_colors.dart';
import '../../data/areas/area_store.dart';
import '../../data/areas/areas_repository.dart';
import '../../widgets/attribution_bar.dart';

/// Live map of one downloaded area: basemap, hillshade, pistes, lifts, huts.
/// Own position and the live panel follow in phase 3.
class MapScreen extends StatefulWidget {
  const MapScreen({
    super.key,
    required this.area,
    required this.repository,
    required this.worksOffline,
  });

  final InstalledArea area;
  final AreasRepository repository;
  final bool worksOffline;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  late Future<String> _style;
  MapLibreMapController? _map;
  bool _hillshade = true;

  @override
  void initState() {
    super.initState();
    _style = widget.repository.style(widget.area);
  }

  @override
  void didUpdateWidget(MapScreen old) {
    super.didUpdateWidget(old);
    if (old.area.folderName != widget.area.folderName) {
      _style = widget.repository.style(widget.area);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.area.manifest;
    return FutureBuilder<String>(
      future: _style,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _Message('De kaart kon niet laden: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const ColoredBox(
            color: AppColors.map,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return Stack(
          children: [
            Positioned.fill(
              child: MapLibreMap(
                key: ValueKey(widget.area.folderName),
                styleString: snapshot.data!,
                initialCameraPosition: CameraPosition(
                  target: LatLng(m.center[1], m.center[0]),
                  zoom: 12.5,
                ),
                cameraTargetBounds: CameraTargetBounds(LatLngBounds(
                  southwest: LatLng(m.bbox[1] - 0.02, m.bbox[0] - 0.03),
                  northeast: LatLng(m.bbox[3] + 0.02, m.bbox[2] + 0.03),
                )),
                minMaxZoomPreference: const MinMaxZoomPreference(10, 17.5),
                tiltGesturesEnabled: true,
                compassEnabled: true,
                compassViewPosition: CompassViewPosition.topRight,
                compassViewMargins: const Point(16, 110),
                // Our own AttributionBar is always visible instead.
                attributionEnabled: false,
                foregroundLoadColor: AppColors.map,
                onMapCreated: (c) => _map = c,
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: _StatusPill(name: m.name, offline: widget.worksOffline),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _MapButton(
                        icon: Icons.layers_outlined,
                        label: 'Kaartlagen',
                        onPressed: _showLayers,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 8,
              bottom: 8,
              right: 72,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: AttributionBar(text: m.attribution),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showLayers() {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
            child: SwitchListTile(
              title: const Text('Reliëf'),
              subtitle: const Text('Schaduw van de bergen'),
              value: _hillshade,
              onChanged: (v) {
                setSheet(() => _hillshade = v);
                setState(() {});
                _map?.setLayerVisibility('hillshade', v);
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.name, required this.offline});

  final String name;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: offline ? AppColors.good : const Color(0xFFFACC15),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              '${offline ? 'Offline' : 'Online test'} · $name',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  const _MapButton({required this.icon, required this.label, required this.onPressed});

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: IconButton(
        onPressed: onPressed,
        tooltip: label,
        icon: Icon(icon, size: 20),
        color: AppColors.text,
        style: IconButton.styleFrom(backgroundColor: AppColors.background),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );
}
