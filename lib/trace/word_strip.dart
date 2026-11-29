import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'letters.dart';
import 'trace_controller.dart';

/// The dotted word. Calls back with the global centre of a finished letter.
class WordStrip extends StatefulWidget {
  const WordStrip({
    super.key,
    required this.controller,
    required this.onLetterDone,
    required this.onWordDone,
  });

  final TraceController controller;
  final void Function(String character, Offset globalCentre) onLetterDone;
  final VoidCallback onWordDone;

  @override
  State<WordStrip> createState() => _WordStripState();
}

class _WordStripState extends State<WordStrip> with TickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );
  int _bouncing = -1;
  int? _pointer;

  TraceController get _trace => widget.controller;

  @override
  void initState() {
    super.initState();
    _trace.onLetterDone = (i) {
      _bouncing = i;
      _bounce.forward(from: 0);
      final box = context.findRenderObject()! as RenderBox;
      final fit = WordFit(box.size, _trace);
      widget.onLetterDone(
        _trace.letters[i].character,
        box.localToGlobal(fit.toScreen(_trace.letters[i].bounds.center)),
      );
    };
    _trace.onWordDone = widget.onWordDone;
  }

  @override
  void dispose() {
    _trace.onLetterDone = null;
    _trace.onWordDone = null;
    _pulse.dispose();
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final fit = WordFit(constraints.biggest, _trace);
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null) return;
          _pointer = e.pointer;
          _trace.touchDown(fit.toWord(e.localPosition));
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) _trace.touchMove(fit.toWord(e.localPosition));
        },
        onPointerUp: _lift,
        onPointerCancel: _lift,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: _WordPainter(_trace, _pulse, _bounce, () => _bouncing),
          ),
        ),
      );
    });
  }

  void _lift(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    _trace.touchUp();
  }
}

/// Maps between the strip on screen and letter units.
class WordFit {
  WordFit(Size size, TraceController trace) {
    final wordWidth = trace.width;
    final tall = trace.bottom - kLetterTop;
    scale = math.min((size.width - 48) / wordWidth, (size.height - 12) / tall);
    _origin = Offset(
      (size.width - wordWidth * scale) / 2,
      (size.height - tall * scale) / 2 - kLetterTop * scale,
    );
  }

  late final double scale;
  late final Offset _origin;

  Offset toScreen(Offset word) => _origin + word * scale;
  Offset toWord(Offset screen) => (screen - _origin) / scale;
}

class _WordPainter extends CustomPainter {
  _WordPainter(this.trace, this.pulse, this.bounce, this.bouncing)
    : super(repaint: Listenable.merge([trace, pulse, bounce]));

  final TraceController trace;
  final Animation<double> pulse;
  final Animation<double> bounce;
  final int Function() bouncing;

  static const _inks = [
    Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFF2E9E44),
    Color(0xFF1E88E5), Color(0xFF8E24AA), Color(0xFFEC407A),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final fit = WordFit(size, trace);
    final s = fit.scale;

    // Handwriting lines.
    final rule = Paint()
      ..color = const Color(0xFFCFE3F7)
      ..strokeWidth = 2;
    for (final y in [for (final b in trace.baselines) ...[b - 100, b]]) {
      final sy = fit.toScreen(Offset(0, y)).dy;
      canvas.drawLine(Offset(12, sy), Offset(size.width - 12, sy), rule);
    }

    for (var i = 0; i < trace.letters.length; i++) {
      final letter = trace.letters[i];
      final ink = _inks[i % _inks.length];
      final hop = i == bouncing() && bounce.isAnimating ? bounce.value : 0.0;
      canvas.save();
      if (hop > 0) {
        final centre = fit.toScreen(letter.bounds.center);
        canvas.translate(centre.dx, centre.dy);
        canvas.scale(1 + math.sin(hop * math.pi) * 0.3);
        canvas.rotate(math.sin(hop * math.pi * 3) * 0.12);
        canvas.translate(-centre.dx, -centre.dy);
      }
      for (var j = 0; j < letter.strokes.length; j++) {
        final dots = letter.strokes[j];
        final done = trace.collected(i, j);
        final waiting = Paint()
          ..color = i == trace.letterIndex
              ? const Color(0xFF8A8FA3)
              : const Color(0xFFBFC3D1);
        for (var k = done; k < dots.length; k++) {
          canvas.drawCircle(fit.toScreen(dots[k]), 3.1 * s, waiting);
        }
        if (done > 0) {
          // Curve through the dots, so round letters look round.
          final first = fit.toScreen(dots[0]);
          final path = Path()..moveTo(first.dx, first.dy);
          for (var k = 1; k < done; k++) {
            final o = fit.toScreen(dots[k]);
            if (k == done - 1) {
              path.lineTo(o.dx, o.dy);
            } else {
              final mid = (o + fit.toScreen(dots[k + 1])) / 2;
              path.quadraticBezierTo(o.dx, o.dy, mid.dx, mid.dy);
            }
          }
          if (done == 1) {
            canvas.drawCircle(fit.toScreen(dots[0]), 6 * s, Paint()..color = ink);
          } else {
            canvas.drawPath(
              path,
              Paint()
                ..color = ink
                ..style = PaintingStyle.stroke
                ..strokeWidth = 12 * s
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round,
            );
          }
        }
      }
      canvas.restore();
    }

    // "Go here next".
    final next = trace.nextDot;
    if (next != null) {
      final o = fit.toScreen(next);
      final p = pulse.value;
      canvas.drawCircle(
        o, (7 + 13 * p) * s,
        Paint()..color = const Color(0xFF2ECC71).withValues(alpha: 0.55 * (1 - p)));
      canvas.drawCircle(o, 7 * s, Paint()..color = const Color(0xFF2ECC71));
    }
  }

  @override
  bool shouldRepaint(_WordPainter old) => true;
}
