import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// Side of a pattern tile in canvas pixels.
const double kTile = 160;

enum Pattern {
  nightSky('Night sky', Color(0xFF1B2A5C)),
  rainbow('Rainbow', Color(0xFFFFFFFF)),
  dots('Polka dots', Color(0xFFFFE082)),
  hearts('Hearts', Color(0xFFFFD1E0)),
  tiger('Tiger', Color(0xFFFFA63D)),
  leopard('Leopard', Color(0xFFF2C879)),
  scales('Fish scales', Color(0xFF4DD0C4)),
  waves('Waves', Color(0xFF4FA8F0)),
  grass('Grass', Color(0xFF7CC45C)),
  flowers('Flowers', Color(0xFFC5E8A5)),
  bricks('Bricks', Color(0xFFE8D6C4)),
  sprinkles('Sprinkles', Color(0xFFFFC2DC));

  const Pattern(this.label, this.background);

  final String label;
  final Color background;
}

/// Draws every pattern tile once, then hands out shaders for them.
///
/// Shaders are anchored to the canvas rather than to the stroke, so a pattern
/// lines up with itself wherever it is painted.
class PatternLibrary {
  static final Map<Pattern, Image> _tiles = {};

  static Future<void> load() async {
    for (final p in Pattern.values) {
      if (p == Pattern.rainbow || _tiles.containsKey(p)) continue;
      final recorder = PictureRecorder();
      drawTile(Canvas(recorder), p);
      final picture = recorder.endRecording();
      _tiles[p] = await picture.toImage(kTile.toInt(), kTile.toInt());
      picture.dispose();
    }
  }

  static Shader? shader(Pattern p) {
    if (p == Pattern.rainbow) {
      return Gradient.linear(
        Offset.zero,
        const Offset(150, 150),
        const [
          Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFFFDD835),
          Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA),
          Color(0xFFE53935),
        ],
        const [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6, 1],
        TileMode.repeated,
      );
    }
    final tile = _tiles[p];
    if (tile == null) return null;
    return ImageShader(
      tile,
      TileMode.repeated,
      TileMode.repeated,
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
    );
  }

  static void drawTile(Canvas canvas, Pattern p) {
    canvas.clipRect(const Rect.fromLTWH(0, 0, kTile, kTile));
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, kTile, kTile),
      Paint()..color = p.background,
    );
    if (p == Pattern.scales) {
      // Overlapping rows depend on drawing order, so this one covers the edges
      // itself.
      _drawMotif(canvas, p);
      return;
    }
    // Draw nine times, shifted by a tile, so anything crossing an edge
    // carries on from the opposite side.
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        canvas.save();
        canvas.translate(dx * kTile, dy * kTile);
        _drawMotif(canvas, p);
        canvas.restore();
      }
    }
  }

  static void _drawMotif(Canvas canvas, Pattern p) {
    Paint fill(int c) => Paint()..color = Color(c);
    Paint pen(int c, double w) => Paint()
      ..color = Color(c)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;

    switch (p) {
      case Pattern.rainbow:
        break;
      case Pattern.nightSky:
        _star(canvas, const Offset(40, 40), 24, fill(0xFFFFE36E));
        _star(canvas, const Offset(118, 108), 17, fill(0xFFFFE36E));
        _star(canvas, const Offset(112, 28), 9, fill(0xFFFFFFFF));
        _star(canvas, const Offset(34, 122), 11, fill(0xFFFFFFFF));
        for (final o in const [
          Offset(76, 72), Offset(146, 62), Offset(72, 146), Offset(8, 84), Offset(78, 8),
        ]) {
          canvas.drawCircle(o, 3.5, fill(0xFFFFFFFF));
        }
      case Pattern.dots:
        canvas.drawCircle(const Offset(40, 40), 21, fill(0xFFEF5350));
        canvas.drawCircle(const Offset(120, 40), 21, fill(0xFF42A5F5));
        canvas.drawCircle(const Offset(40, 120), 21, fill(0xFF66BB6A));
        canvas.drawCircle(const Offset(120, 120), 21, fill(0xFFAB47BC));
      case Pattern.hearts:
        _heart(canvas, const Offset(42, 40), 26, fill(0xFFE83E6F));
        _heart(canvas, const Offset(120, 112), 26, fill(0xFFF5709A));
        _heart(canvas, const Offset(122, 34), 13, fill(0xFFF5709A));
        _heart(canvas, const Offset(40, 116), 13, fill(0xFFE83E6F));
      case Pattern.tiger:
        final stripe = fill(0xFF3B2414);
        for (final (x, y) in const [(0.0, 10.0), (80.0, 10.0), (40.0, 90.0), (120.0, 90.0)]) {
          canvas.drawPath(
            Path()
              ..moveTo(x + 30, y - 6)
              ..cubicTo(x + 8, y + 20, x + 44, y + 36, x + 22, y + 70)
              ..cubicTo(x + 60, y + 38, x + 26, y + 22, x + 30, y - 6)
              ..close(),
            stripe,
          );
        }
      case Pattern.leopard:
        for (final (x, y, r) in const [
          (34.0, 36.0, 19.0), (112.0, 26.0, 15.0), (80.0, 84.0, 18.0),
          (20.0, 112.0, 14.0), (136.0, 112.0, 19.0), (66.0, 144.0, 12.0),
        ]) {
          final o = Offset(x, y);
          canvas.drawCircle(o, r * 0.62, fill(0xFFC98A3B));
          final ring = Rect.fromCircle(center: o, radius: r);
          final ink = pen(0xFF4A2C17, r * 0.46);
          canvas.drawArc(ring, 0.2 + x, 1.4, false, ink);
          canvas.drawArc(ring, 2.3 + x, 1.3, false, ink);
          canvas.drawArc(ring, 4.4 + x, 1.1, false, ink);
        }
      case Pattern.scales:
        // Lowest row first, so each row overlaps the one beneath it.
        for (var row = 5; row >= -1; row--) {
          for (var col = -1; col < 4; col++) {
            final o = Offset(col * 53.333 + (row.isOdd ? 26.667 : 0), row * 40.0);
            canvas.drawCircle(o, 29, fill(row.isOdd ? 0xFF4DD0C4 : 0xFF2FB5AE));
            canvas.drawCircle(o, 29, pen(0xFF0E7F86, 4));
          }
        }
      case Pattern.waves:
        for (var row = 0; row < 4; row++) {
          final y = row * 40.0 + 20;
          final path = Path()..moveTo(-40, y);
          for (var x = -40.0; x < 200; x += 40) {
            path.relativeQuadraticBezierTo(20, ((x / 40).round().isEven) ? -24 : 24, 40, 0);
          }
          canvas.drawPath(path, pen(row.isEven ? 0xFFFFFFFF : 0xFF1668C4, 9));
        }
      case Pattern.grass:
        final rnd = math.Random(4);
        for (var i = 0; i < 26; i++) {
          final x = rnd.nextDouble() * kTile, y = rnd.nextDouble() * kTile;
          final lean = rnd.nextDouble() * 22 - 11;
          canvas.drawPath(
            Path()
              ..moveTo(x, y)
              ..quadraticBezierTo(x, y - 18, x + lean, y - 34),
            pen(i.isEven ? 0xFF3C8F33 : 0xFF57AE41, 6),
          );
        }
      case Pattern.flowers:
        void flower(Offset o, double r, int petal) {
          for (var i = 0; i < 5; i++) {
            final a = i / 5 * math.pi * 2 - math.pi / 2;
            canvas.drawCircle(
              o + Offset(math.cos(a), math.sin(a)) * r, r * 0.68, fill(petal));
          }
          canvas.drawCircle(o, r * 0.6, fill(0xFFFFD54F));
        }
        flower(const Offset(42, 42), 17, 0xFFF06292);
        flower(const Offset(120, 116), 17, 0xFF9575CD);
        flower(const Offset(120, 34), 10, 0xFFFFFFFF);
        flower(const Offset(38, 122), 10, 0xFFFF8A65);
      case Pattern.bricks:
        for (var row = 0; row < 4; row++) {
          for (var col = 0; col < 2; col++) {
            final x = col * 80.0 + (row.isOdd ? 40 : 0);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(x + 3, row * 40.0 + 3, 74, 34), const Radius.circular(5)),
              fill((row + col).isEven ? 0xFFC9583E : 0xFFB84A33),
            );
          }
        }
      case Pattern.sprinkles:
        const colours = [0xFFE53935, 0xFF1E88E5, 0xFFFDD835, 0xFF43A047, 0xFFFFFFFF, 0xFF8E24AA];
        for (var i = 0; i < 16; i++) {
          final o = Offset((i % 4) * 40.0 + 20 + (i * 7 % 11), (i ~/ 4) * 40.0 + 20 - (i * 5 % 9));
          final a = i * 1.1;
          final d = Offset(math.cos(a), math.sin(a)) * 10;
          canvas.drawLine(o - d, o + d, pen(colours[i % 6], 9));
        }
    }
  }

  static void _star(Canvas canvas, Offset o, double r, Paint paint) =>
      canvas.drawPath(starPath(o, r), paint);

  static void _heart(Canvas canvas, Offset o, double r, Paint paint) {
    canvas.drawPath(
      Path()
        ..moveTo(o.dx, o.dy + r)
        ..cubicTo(o.dx - r * 1.9, o.dy - r * 0.2, o.dx - r * 0.8, o.dy - r * 1.4, o.dx, o.dy - r * 0.4)
        ..cubicTo(o.dx + r * 0.8, o.dy - r * 1.4, o.dx + r * 1.9, o.dy - r * 0.2, o.dx, o.dy + r)
        ..close(),
      paint,
    );
  }
}

Path starPath(Offset o, double r) {
  final path = Path();
  for (var i = 0; i < 10; i++) {
    final a = i / 10 * math.pi * 2 - math.pi / 2;
    final q = i.isOdd ? r * 0.45 : r;
    final pt = o + Offset(math.cos(a), math.sin(a)) * q;
    i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
  }
  return path..close();
}
