import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;

List<Point<double>>? detectDocumentCorners(img.Image photo) {
  final longest = max(photo.width, photo.height);
  final sample = longest <= 220
      ? photo
      : img.copyResize(photo,
          width: photo.width >= photo.height ? 220 : null,
          height: photo.height > photo.width ? 220 : null,
          interpolation: img.Interpolation.average);
  final w = sample.width, h = sample.height;
  if (min(w, h) < 24) return null;
  final values = Uint8List(w * h);
  final border = <int>[], center = <int>[];
  for (final pixel in sample) {
    final x = pixel.x, y = pixel.y;
    final value = (sample.numChannels < 3 ? pixel.r : pixel.luminance).round();
    values[y * w + x] = value;
    if (x < 3 || y < 3 || x >= w - 3 || y >= h - 3) border.add(value);
    if (x > w * .35 && x < w * .65 && y > h * .35 && y < h * .65) {
      center.add(value);
    }
  }
  border.sort();
  center.sort();
  final outside = border[border.length ~/ 2];
  final inside = center[center.length ~/ 2];
  final thresholds = <(double, bool)>{
    for (final delta in [8, 18, 38]) ...[
      ((outside + delta).toDouble(), true),
      ((outside - delta).toDouble(), false),
    ],
    if ((inside - outside).abs() >= 16)
      ((inside + outside) / 2, inside > outside),
  };
  final mask = Uint8List(values.length);
  final queue = Int32List(values.length);
  (double, List<Point<int>>)? best;
  for (final (threshold, bright) in thresholds) {
    for (var i = 0; i < mask.length; i++) {
      mask[i] =
          (bright ? values[i] > threshold : values[i] < threshold) ? 1 : 0;
    }
    final candidate = _bestComponent(mask, queue, w, h);
    if (candidate != null && (best == null || candidate.$1 > best.$1)) {
      best = candidate;
    }
  }
  if (best == null) return null;
  final corners = best.$2;
  final scores = corners.map((p) => p.x / w + p.y / h).toList();
  final start = scores.indexOf(scores.reduce(min));
  return [
    for (var i = 0; i < 4; i++)
      Point(corners[(start + i) % 4].x / (w - 1),
          corners[(start + i) % 4].y / (h - 1)),
  ];
}

(double, List<Point<int>>)? _bestComponent(
    Uint8List mask, Int32List queue, int width, int height) {
  final minArea = max(64, (mask.length * .022).round());
  final maxArea = (mask.length * .92).round();
  (double, List<Point<int>>)? best;
  for (var i = 0; i < mask.length; i++) {
    if (mask[i] == 0) continue;
    var head = 0, tail = 0;
    var touchesFrame = false;
    void enqueue(int index) {
      if (mask[index] == 0) return;
      queue[tail++] = index;
      mask[index] = 0;
    }

    enqueue(i);
    while (head < tail) {
      final k = queue[head++];
      final x = k % width, y = k ~/ width;
      if (x > 0) enqueue(k - 1);
      if (x < width - 1) enqueue(k + 1);
      if (y > 0) enqueue(k - width);
      if (y < height - 1) enqueue(k + width);
      touchesFrame |= x == 0 || y == 0 || x == width - 1 || y == height - 1;
    }
    if (touchesFrame || tail < minArea || tail > maxArea) continue;
    final left = List.filled(height, width);
    final right = List.filled(height, -1);
    for (var n = 0; n < tail; n++) {
      final x = queue[n] % width, y = queue[n] ~/ width;
      left[y] = min(left[y], x);
      right[y] = max(right[y], x);
    }
    final candidate = _quadrilateral([
      for (var y = 0; y < height; y++)
        if (right[y] >= 0) ...[Point(left[y], y), Point(right[y], y)],
    ], tail);
    if (candidate != null && (best == null || candidate.$1 > best.$1)) {
      best = candidate;
    }
  }
  return best;
}

(double, List<Point<int>>)? _quadrilateral(List<Point<int>> edge, int pixels) {
  final hull = _hull(edge);
  if (hull.length < 4) return null;
  final area = _area(hull);
  while (hull.length > 4) {
    var index = 0;
    var smallest = double.infinity;
    for (var i = 0; i < hull.length; i++) {
      final size = _turn(hull[(i + hull.length - 1) % hull.length], hull[i],
              hull[(i + 1) % hull.length])
          .abs();
      if (size < smallest) {
        smallest = size.toDouble();
        index = i;
      }
    }
    hull.removeAt(index);
  }
  final quadArea = _area(hull);
  if (quadArea < area * .83 || pixels < area * .72) return null;
  final sides = [
    for (var i = 0; i < 4; i++) hull[i].distanceTo(hull[(i + 1) % 4]),
  ];
  if (sides.reduce(min) < sides.reduce(max) / 8) return null;
  return (quadArea * (quadArea / area), hull);
}

int _turn(Point<int> a, Point<int> b, Point<int> c) =>
    (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x);

double _area(List<Point<int>> points) {
  var sum = 0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i], b = points[(i + 1) % points.length];
    sum += a.x * b.y - b.x * a.y;
  }
  return sum.abs() / 2;
}

List<Point<int>> _hull(List<Point<int>> points) {
  points.sort((a, b) => a.x == b.x ? a.y.compareTo(b.y) : a.x.compareTo(b.x));
  List<Point<int>> half(Iterable<Point<int>> ordered) {
    final result = <Point<int>>[];
    for (final point in ordered) {
      while (result.length > 1 &&
          _turn(result[result.length - 2], result.last, point) <= 0) {
        result.removeLast();
      }
      result.add(point);
    }
    return result..removeLast();
  }

  return [...half(points), ...half(points.reversed)];
}
