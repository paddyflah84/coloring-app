import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'patterns.dart';

/// What a marker or fill puts on the page: a flat colour or a pattern.
class Brush {
  const Brush.color(this.name, this.color) : pattern = null;
  Brush.pattern(Pattern this.pattern)
    : name = pattern.label,
      color = pattern.background;

  final String name;
  final Color color;
  final Pattern? pattern;

  Paint paint() {
    final p = Paint()
      ..color = color
      ..isAntiAlias = true;
    final shader = pattern == null ? null : PatternLibrary.shader(pattern!);
    if (shader != null) {
      p.color = const Color(0xFFFFFFFF);
      p.shader = shader;
      p.filterQuality = ui.FilterQuality.low;
    }
    return p;
  }
}

const List<Brush> kColourBrushes = [
  Brush.color('Red', Color(0xFFE53935)),
  Brush.color('Orange', Color(0xFFFB8C00)),
  Brush.color('Yellow', Color(0xFFFDD835)),
  Brush.color('Light green', Color(0xFF9CCC65)),
  Brush.color('Green', Color(0xFF2E9E44)),
  Brush.color('Turquoise', Color(0xFF26C6DA)),
  Brush.color('Sky blue', Color(0xFF64B5F6)),
  Brush.color('Blue', Color(0xFF1E5FD0)),
  Brush.color('Purple', Color(0xFF8E44AD)),
  Brush.color('Pink', Color(0xFFF48FB1)),
  Brush.color('Peach', Color(0xFFFFCCA5)),
  Brush.color('Brown', Color(0xFF8D5A3B)),
  Brush.color('Grey', Color(0xFF9E9E9E)),
  Brush.color('Black', Color(0xFF303030)),
];

final List<Brush> kPatternBrushes = [
  for (final p in Pattern.values) Brush.pattern(p),
];
