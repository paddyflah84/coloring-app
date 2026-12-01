import 'dart:math' as math;
import 'dart:typed_data';

/// Splits a black-and-white drawing into its enclosed white areas.
///
/// Every pixel gets a label: 0 means "no area" and only occurs when the
/// drawing has no usable white at all. Labels are grown underneath the black
/// lines, so painting an area never leaves a pale halo along its outline.
class RegionMap {
  RegionMap._(this.width, this.height, this.labels, this.regions);

  final int width;
  final int height;
  final Uint16List labels;

  /// Indexed by label - 1.
  final List<RegionBounds> regions;

  int get count => regions.length;

  int labelAt(double x, double y) {
    final px = x.floor().clamp(0, width - 1);
    final py = y.floor().clamp(0, height - 1);
    return labels[py * width + px];
  }

  RegionBounds boundsOf(int label) => regions[label - 1];

  /// RGBA bytes covering the region's bounds: opaque inside, clear outside.
  Uint8List maskPixels(int label) {
    final b = boundsOf(label);
    final out = Uint8List(b.width * b.height * 4);
    for (var y = 0; y < b.height; y++) {
      var src = (b.top + y) * width + b.left;
      var dst = y * b.width * 4;
      for (var x = 0; x < b.width; x++, src++, dst += 4) {
        if (labels[src] == label) {
          out[dst] = out[dst + 1] = out[dst + 2] = out[dst + 3] = 255;
        }
      }
    }
    return out;
  }

  /// [luminance] has one byte per pixel, 0 = black and 255 = white.
  ///
  /// [gapRadius] closes breaks in the outline up to about twice that many
  /// pixels wide; areas smaller than [minArea] are treated as specks.
  static RegionMap compute(
    Uint8List luminance,
    int width,
    int height, {
    int threshold = 150,
    int gapRadius = 3,
    int minArea = 450,
  }) {
    assert(luminance.length == width * height);
    final n = width * height;
    final isLine = Uint8List(n);
    for (var i = 0; i < n; i++) {
      if (luminance[i] < threshold) isLine[i] = 1;
    }
    final thick = _dilate(isLine, width, height, gapRadius);

    // Label connected areas that stay clear of the thickened lines.
    final labels = Uint16List(n);
    final regions = <RegionBounds>[];
    final seen = Uint8List(n);
    final queue = Int32List(n);
    for (var start = 0; start < n; start++) {
      if (thick[start] == 1 || seen[start] == 1) continue;
      var head = 0, tail = 0;
      queue[tail++] = start;
      seen[start] = 1;
      void visit(int q) {
        if (thick[q] == 0 && seen[q] == 0) {
          seen[q] = 1;
          queue[tail++] = q;
        }
      }

      while (head < tail) {
        final q = queue[head++];
        final x = q % width;
        if (x > 0) visit(q - 1);
        if (x < width - 1) visit(q + 1);
        if (q >= width) visit(q - width);
        if (q < n - width) visit(q + width);
      }
      if (tail < minArea || regions.length >= 65534) continue;
      regions.add(RegionBounds._(area: tail));
      final label = regions.length;
      for (var i = 0; i < tail; i++) {
        labels[queue[i]] = label;
      }
    }

    // Grow back through white first, so corners rejoin their own area, then
    // underneath the lines.
    _grow(labels, width, height, queue, (q) => isLine[q] == 0);
    _grow(labels, width, height, queue, (_) => true);

    for (var y = 0, i = 0; y < height; y++) {
      for (var x = 0; x < width; x++, i++) {
        final l = labels[i];
        if (l != 0) regions[l - 1]._include(x, y);
      }
    }
    return RegionMap._(width, height, labels, regions);
  }

  static void _grow(
    Uint16List labels,
    int width,
    int height,
    Int32List queue,
    bool Function(int) allowed,
  ) {
    final n = labels.length;
    var head = 0, tail = 0;
    for (var i = 0; i < n; i++) {
      if (labels[i] != 0) queue[tail++] = i;
    }
    while (head < tail) {
      final q = queue[head++];
      final label = labels[q];
      final x = q % width;
      void visit(int m) {
        if (labels[m] == 0 && allowed(m)) {
          labels[m] = label;
          queue[tail++] = m;
        }
      }

      if (x > 0) visit(q - 1);
      if (x < width - 1) visit(q + 1);
      if (q >= width) visit(q - width);
      if (q < n - width) visit(q + width);
    }
  }

  /// Square dilation, done as a horizontal then a vertical pass.
  static Uint8List _dilate(Uint8List src, int width, int height, int r) {
    if (r <= 0) return src;
    final mid = Uint8List(src.length);
    for (var y = 0; y < height; y++) {
      var last = -1 << 30;
      for (var x = 0; x < width; x++) {
        if (src[y * width + x] == 1) last = x;
        if (x - last <= r) mid[y * width + x] = 1;
      }
      last = 1 << 30;
      for (var x = width - 1; x >= 0; x--) {
        if (src[y * width + x] == 1) last = x;
        if (last - x <= r) mid[y * width + x] = 1;
      }
    }
    final out = Uint8List(src.length);
    for (var x = 0; x < width; x++) {
      var last = -1 << 30;
      for (var y = 0; y < height; y++) {
        if (mid[y * width + x] == 1) last = y;
        if (y - last <= r) out[y * width + x] = 1;
      }
      last = 1 << 30;
      for (var y = height - 1; y >= 0; y--) {
        if (mid[y * width + x] == 1) last = y;
        if (last - y <= r) out[y * width + x] = 1;
      }
    }
    return out;
  }
}

class RegionBounds {
  RegionBounds._({required this.area});

  /// Pixels of clear white, before growing under the lines.
  final int area;
  int left = 1 << 30, top = 1 << 30, right = -1, bottom = -1;

  int get width => right - left + 1;
  int get height => bottom - top + 1;

  void _include(int x, int y) {
    left = math.min(left, x);
    right = math.max(right, x);
    top = math.min(top, y);
    bottom = math.max(bottom, y);
  }
}
