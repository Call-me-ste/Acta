import 'dart:math' as math;

import 'package:flutter/rendering.dart';

/// Disegna il micro-badge numerico dei To do aperti nell'angolo in alto a
/// destra della cella, mantenendo il numero del giorno perfettamente centrato.
void dipingiBadgeTodoMese(
  Canvas canvas,
  Rect cella,
  TextPainter badge,
  Paint vernice, {
  required Color sfondo,
}) {
  final larghezza = math.max(badge.width + 6.0, 14.0);
  final altezzaPill = math.max(badge.height + 1.0, 12.0);
  final rect = Rect.fromLTWH(
    cella.right - 1.5 - larghezza,
    cella.top + 0.5,
    larghezza,
    altezzaPill,
  );
  vernice
    ..style = PaintingStyle.fill
    ..color = sfondo;
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect, const Radius.circular(6)),
    vernice,
  );
  badge.paint(
    canvas,
    Offset(
      rect.left + (rect.width - badge.width) / 2,
      rect.top + (rect.height - badge.height) / 2,
    ),
  );
}
