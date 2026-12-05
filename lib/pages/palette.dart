import 'package:material_ui/material_ui.dart';

import '../paint/brush.dart';

/// Two rows of colours, then a row of patterns that scrolls sideways.
class Palette extends StatelessWidget {
  const Palette({super.key, required this.selected, required this.onSelect});

  final Brush selected;
  final ValueChanged<Brush> onSelect;

  static const double _swatch = 56;

  /// The palette's full height.
  static const double height = _swatch * 3 + 8;

  @override
  Widget build(BuildContext context) {
    final half = (kColourBrushes.length / 2).ceil();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in [kColourBrushes.sublist(0, half), kColourBrushes.sublist(half)])
          SizedBox(
            height: _swatch,
            child: Row(children: [for (final b in row) Expanded(child: _button(b))]),
          ),
        SizedBox(
          height: _swatch + 8,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.only(top: 4),
            children: [
              for (final b in kPatternBrushes)
                SizedBox(width: _swatch + 8, child: _button(b)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _button(Brush brush) {
    final isSelected = identical(brush, selected);
    return Semantics(
      label: brush.name,
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(brush),
        child: AnimatedScale(
          scale: isSelected ? 1 : 0.84,
          duration: const Duration(milliseconds: 160),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: CustomPaint(
              size: Size.infinite,
              painter: _SwatchPainter(brush, isSelected),
            ),
          ),
        ),
      ),
    );
  }
}

class _SwatchPainter extends CustomPainter {
  _SwatchPainter(this.brush, this.selected);

  final Brush brush;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size, Radius.circular(brush.pattern == null ? 28 : 14));
    canvas.save();
    canvas.clipRRect(box);
    // Shrink patterns so a whole motif shows in the swatch.
    const shrink = 0.5;
    canvas.scale(shrink);
    canvas.drawRect(Offset.zero & size / shrink, brush.paint());
    canvas.restore();
    canvas.drawRRect(
      box.deflate(selected ? 2 : 1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 5 : 2
        ..color = selected ? const Color(0xFF2B2B3D) : Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SwatchPainter old) =>
      old.brush != brush || old.selected != selected;
}
