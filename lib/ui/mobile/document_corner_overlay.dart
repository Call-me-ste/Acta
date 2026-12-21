part of 'document_corner_editor.dart';

class _CornerMagnifier extends StatelessWidget {
  const _CornerMagnifier(
      {required this.file,
      required this.size,
      required this.point,
      required this.color});
  final File file;
  final Size size;
  final math.Point<double> point;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const diameter = 112.0;
    const zoom = 4.0;
    return ClipOval(
      key: const ValueKey('scan-magnifier'),
      child: SizedBox.square(
        dimension: diameter,
        child: Stack(
          children: [
            ColoredBox(color: Theme.of(context).colorScheme.surface),
            Positioned(
              left: diameter / 2 - point.x * size.width * zoom,
              top: diameter / 2 - point.y * size.height * zoom,
              width: size.width * zoom,
              height: size.height * zoom,
              child: Image.file(file, fit: BoxFit.fill),
            ),
            Center(child: Icon(Icons.add, size: 26, color: color)),
            Positioned.fill(
                child: DecoratedBox(
                    decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 2),
            ))),
          ],
        ),
      ),
    );
  }
}

class _Outline extends CustomPainter {
  _Outline(this.points, this.color, this.zoom);
  final List<math.Point<double>> points;
  final Color color;
  final double zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addPolygon([
        for (final point in points)
          Offset(point.x * size.width, point.y * size.height),
      ], true);
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(outline, Offset.zero);
    canvas.drawPath(outside, Paint()..color = Colors.black45);
    canvas.drawPath(
        outline,
        Paint()
          ..color = color
          ..strokeWidth = 2 / zoom
          ..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_Outline oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.zoom != zoom ||
      !listEquals(oldDelegate.points, points);
}
