import 'dart:typed_data';

import 'package:colouring_app/art/region_map.dart';
import 'package:flutter_test/flutter_test.dart';

const n = 100;

/// White page with a 4px black square outline from 20 to 80.
Uint8List box({int gap = 0, bool speck = false}) {
  final lum = Uint8List(n * n)..fillRange(0, n * n, 255);
  for (var y = 20; y < 80; y++) {
    for (var x = 20; x < 80; x++) {
      final edge = x < 24 || x >= 76 || y < 24 || y >= 76;
      if (edge) lum[y * n + x] = 0;
    }
  }
  for (var x = 50; x < 50 + gap; x++) {
    for (var y = 20; y < 24; y++) {
      lum[y * n + x] = 255;
    }
  }
  if (speck) {
    // A solid blob with a 12px hole in it: too small to be its own area.
    for (var y = 40; y < 60; y++) {
      for (var x = 40; x < 60; x++) {
        final hole = x >= 44 && x < 56 && y >= 44 && y < 56;
        lum[y * n + x] = hole ? 255 : 0;
      }
    }
  }
  return lum;
}

RegionMap map(Uint8List lum) => RegionMap.compute(lum, n, n);

void main() {
  test('a closed shape is separate from the background', () {
    final m = map(box());
    expect(m.count, 2);
    expect(m.labelAt(50, 50), isNot(m.labelAt(5, 5)));
  });

  test('labels grow under the outline, leaving no unlabelled pixels', () {
    final m = map(box());
    expect(m.labels.any((l) => l == 0), isFalse);
    expect(m.labelAt(21, 50), m.labelAt(5, 5));
    expect(m.labelAt(23, 50), m.labelAt(50, 50));
  });

  test('a small break in the outline does not leak', () {
    final m = map(box(gap: 5));
    expect(m.count, 2);
    expect(m.labelAt(50, 50), isNot(m.labelAt(5, 5)));
  });

  test('a wide opening joins the areas', () {
    expect(map(box(gap: 14)).count, 1);
  });

  test('specks are absorbed by a neighbour', () {
    final m = map(box(speck: true));
    expect(m.count, 2);
    expect(m.labelAt(50, 50), isNot(0));
  });

  test('a mask covers exactly its own area', () {
    final m = map(box());
    final label = m.labelAt(50, 50);
    final b = m.boundsOf(label);
    final mask = m.maskPixels(label);
    for (var y = 0; y < b.height; y++) {
      for (var x = 0; x < b.width; x++) {
        final inside = m.labelAt(b.left + x * 1.0, b.top + y * 1.0) == label;
        expect(mask[(y * b.width + x) * 4 + 3], inside ? 255 : 0);
      }
    }
  });

  test('touches outside the page are clamped', () {
    final m = map(box());
    expect(m.labelAt(-50, 5000), m.labelAt(0, n - 1));
  });
}
