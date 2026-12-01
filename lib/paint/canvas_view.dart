import 'package:material_ui/material_ui.dart';

import 'brush.dart';
import 'canvas_controller.dart';

/// The picture being coloured. Follows one finger at a time, so a resting
/// palm or a second hand does nothing.
class CanvasView extends StatefulWidget {
  const CanvasView({
    super.key,
    required this.controller,
    required this.tool,
    required this.brush,
    required this.brushWidth,
    required this.stayInside,
  });

  final CanvasController controller;
  final Tool tool;
  final Brush brush;
  final double brushWidth;
  final bool stayInside;

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  int? _pointer;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final controller = widget.controller;
      final scale = controller.size / constraints.maxWidth;
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (_pointer != null) return;
          _pointer = e.pointer;
          controller.begin(
            e.localPosition * scale,
            widget.tool,
            widget.brush,
            widget.brushWidth,
            stayInside: widget.stayInside,
          );
        },
        onPointerMove: (e) {
          if (e.pointer == _pointer) controller.move(e.localPosition * scale);
        },
        onPointerUp: _lift,
        onPointerCancel: _lift,
        child: RepaintBoundary(
          child: ClipRect(
            child: CustomPaint(
              size: Size.infinite,
              painter: _PagePainter(controller),
            ),
          ),
        ),
      );
    });
  }

  void _lift(PointerEvent e) {
    if (e.pointer != _pointer) return;
    _pointer = null;
    widget.controller.end();
  }
}

class _PagePainter extends CustomPainter {
  _PagePainter(this.controller) : super(repaint: controller);

  final CanvasController controller;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / controller.size);
    controller.drawAll(canvas);
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.controller != controller;
}
