import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// A map pin as a PNG, drawn at [scale]× so it stays sharp (the layer uses
/// iconSize 1/scale). The point of the pin is at the bottom center.
Future<Uint8List> drawPin({required Color color, double scale = 3, double opacity = 1}) async {
  const w = 28.0, h = 38.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);

  // Teardrop: a circle on top, narrowing to the point at the bottom.
  const r = 12.0, cx = w / 2, cy = 13.0;
  final path = Path()
    ..moveTo(cx, h - 1)
    ..cubicTo(cx - 3, h - 10, cx - r, cy + 8, cx - r, cy)
    ..arcToPoint(const Offset(cx + r, cy), radius: const Radius.circular(r))
    ..cubicTo(cx + r, cy + 8, cx + 3, h - 10, cx, h - 1)
    ..close();

  canvas.drawShadow(path, const Color(0xFF000000), 2, false);
  canvas.drawPath(path, Paint()..color = color.withValues(alpha: opacity));
  canvas.drawPath(
    path,
    Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  canvas.drawCircle(const Offset(cx, cy), 4.5, Paint()..color = Colors.white.withValues(alpha: opacity));

  final image = await recorder.endRecording().toImage((w * scale).ceil(), (h * scale).ceil());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}
