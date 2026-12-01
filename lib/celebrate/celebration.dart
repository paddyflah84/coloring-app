import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../paint/patterns.dart';

/// Full-screen party effects, drawn over the page and ignoring touches.
class CelebrationOverlay extends StatefulWidget {
  const CelebrationOverlay({super.key, required this.child});

  final Widget child;

  @override
  State<CelebrationOverlay> createState() => CelebrationOverlayState();
}

class CelebrationOverlayState extends State<CelebrationOverlay>
    with SingleTickerProviderStateMixin {
  static const _colours = [
    Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFFFDD835),
    Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFF06292),
  ];

  final _random = math.Random();
  final _bits = <_Bit>[];
  final _repaint = ValueNotifier(0);
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  double _flash = 0; // Seconds left.
  Color _flashColour = _colours[2];
  double _banner = 0; // Seconds since the banner appeared; 0 = none.
  String _bannerText = '';

  static const double _flashTime = 0.6;
  static const double _bannerTime = 2.8;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  /// A soft flash and a burst of stars at [at], in global coordinates.
  void letter(Offset at) {
    final box = context.findRenderObject()! as RenderBox;
    final o = box.globalToLocal(at);
    _flash = _flashTime;
    _flashColour = _colours[_random.nextInt(_colours.length)];
    for (var i = 0; i < 26; i++) {
      final a = _random.nextDouble() * math.pi * 2;
      final speed = 160 + _random.nextDouble() * 330;
      _bits.add(_Bit(
        o, Offset(math.cos(a), math.sin(a)) * speed + const Offset(0, -160),
        _colour(), 7 + _random.nextDouble() * 10, true, 1.3, _random.nextDouble() * 6));
    }
    _start();
  }

  /// The big one: banner, flash and confetti.
  void word(String text) {
    final size = (context.findRenderObject()! as RenderBox).size;
    _flash = _flashTime;
    _flashColour = _colours[2];
    _banner = 0.0001;
    _bannerText = text;
    for (var i = 0; i < 150; i++) {
      _bits.add(_Bit(
        Offset(_random.nextDouble() * size.width, -20 - _random.nextDouble() * size.height * 0.7),
        Offset(_random.nextDouble() * 120 - 60, 190 + _random.nextDouble() * 190),
        _colour(), 6 + _random.nextDouble() * 8, i % 4 == 0, 4.2, _random.nextDouble() * 6));
    }
    _start();
  }

  Color _colour() => _colours[_random.nextInt(_colours.length)];

  void _start() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    _flash = math.max(0, _flash - dt);
    if (_banner > 0) {
      _banner += dt;
      if (_banner > _bannerTime) _banner = 0;
    }
    for (final b in _bits) {
      b.step(dt);
    }
    _bits.removeWhere((b) => b.life <= 0);
    _repaint.value++;
    if (_flash == 0 && _banner == 0 && _bits.isEmpty) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(painter: _PartyPainter(this), size: Size.infinite),
          ),
        ),
      ],
    );
  }
}

class _Bit {
  _Bit(this.at, this.velocity, this.colour, this.size, this.star, this.life, this.spin);

  Offset at;
  Offset velocity;
  final Color colour;
  final double size;
  final bool star;
  double life;
  double spin;

  void step(double dt) {
    at += velocity * dt;
    velocity += Offset(0, star ? 420 * dt : 60 * dt);
    spin += dt * 4;
    life -= dt;
  }
}

class _PartyPainter extends CustomPainter {
  _PartyPainter(this.state) : super(repaint: state._repaint);

  final CelebrationOverlayState state;

  @override
  void paint(Canvas canvas, Size size) {
    if (state._flash > 0) {
      // One smooth rise and fall; never a strobe.
      final t = 1 - state._flash / CelebrationOverlayState._flashTime;
      final strength = math.sin(t * math.pi) * 0.32;
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = state._flashColour.withValues(alpha: strength),
      );
    }
    for (final b in state._bits) {
      final paint = Paint()
        ..color = b.colour.withValues(alpha: b.life.clamp(0.0, 0.5) * 2);
      canvas.save();
      canvas.translate(b.at.dx, b.at.dy);
      canvas.rotate(b.spin);
      if (b.star) {
        canvas.drawPath(starPath(Offset.zero, b.size), paint);
      } else {
        canvas.scale(1, math.cos(b.spin * 1.7).abs() * 0.8 + 0.2);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: b.size, height: b.size * 1.5), paint);
      }
      canvas.restore();
    }
    if (state._banner > 0) _paintBanner(canvas, size);
  }

  void _paintBanner(Canvas canvas, Size size) {
    const total = CelebrationOverlayState._bannerTime;
    final t = state._banner;
    final grow = Curves.elasticOut.transform((t / 0.9).clamp(0.0, 1.0));
    final fade = ((total - t) / 0.4).clamp(0.0, 1.0);
    TextPainter text(Paint paint) => TextPainter(
      text: TextSpan(
        text: state._bannerText,
        style: TextStyle(fontSize: 68, fontWeight: FontWeight.w900, foreground: paint),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final outline = text(Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeJoin = StrokeJoin.round
      ..color = Colors.white.withValues(alpha: fade));
    final fill = text(Paint()..color = const Color(0xFF6C3FC5).withValues(alpha: fade));
    final fit = math.min(1.0, (size.width - 48) / fill.width);
    canvas.save();
    canvas.translate(size.width / 2, size.height * 0.34);
    canvas.rotate(math.sin(t * 5) * 0.04);
    canvas.scale(grow * fit);
    final corner = Offset(-fill.width / 2, -fill.height / 2);
    outline.paint(canvas, corner);
    fill.paint(canvas, corner);
    canvas.restore();
    outline.dispose();
    fill.dispose();
  }

  @override
  bool shouldRepaint(_PartyPainter old) => old.state != state;
}
