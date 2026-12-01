import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import 'letters.dart';

/// One letter placed within the word, with its dots in word coordinates.
class TraceLetter {
  TraceLetter(this.character, this.bounds, this.strokes);

  final String character;
  final Rect bounds;
  final List<List<Offset>> strokes;
}

/// Follows a finger along a dotted word. Dots are collected in writing order;
/// lifting off keeps progress and nothing can go wrong.
class TraceController extends ChangeNotifier {
  TraceController(this.word, {required this.tolerance}) {
    final lines = splitWord(word);
    final widths = lines.map(wordWidth).toList();
    width = widths.reduce(math.max);
    var y = 0.0;
    for (var i = 0; i < lines.length; i++) {
      if (i > 0) y += kLinePitch + (_hasTail(lines[i - 1]) ? kTailDepth : 0);
      baselines.add(y + 100);
      _placeLine(lines[i], Offset((width - widths[i]) / 2, y));
    }
    final tight = lines.length > 1 && !_hasTail(lines.last);
    bottom = y + kLetterBottom - (tight ? kTailDepth : 0);
  }

  void _placeLine(String line, Offset start) {
    var x = start.dx;
    for (final ch in line.split('')) {
      final letter = kLetters[ch];
      if (letter == null) {
        // Spaces, digits and punctuation are skipped over.
        x += kSpaceWidth;
        continue;
      }
      final origin = Offset(x, start.dy);
      letters.add(TraceLetter(
        ch,
        Rect.fromLTRB(
          x, start.dy + kLetterTop, x + letter.width, start.dy + kLetterBottom),
        [
          for (final s in letter.strokes)
            [for (final d in sampleStroke(s)) d + origin],
        ],
      ));
      x += letter.width + kLetterGap;
    }
  }

  static bool _hasTail(String line) => line.contains(RegExp('[gjpqy]'));

  final String word;

  /// How far from a dot still counts, in letter units.
  double tolerance;

  /// Dots that may be skipped, so a fast or wobbly finger is not held up.
  static const int lookAhead = 2;

  final List<TraceLetter> letters = [];
  late final double width;

  /// Bottom of the last line; the top is always [kLetterTop].
  late final double bottom;

  /// Where each line of writing sits.
  final List<double> baselines = [];

  int get lineCount => baselines.length;

  ValueChanged<int>? onLetterDone;
  VoidCallback? onWordDone;

  int letterIndex = 0;
  int strokeIndex = 0;
  int dotIndex = 0;
  Offset? _last;

  bool get isDone => letterIndex >= letters.length;

  /// The dot the child should head for, or null once finished.
  Offset? get nextDot =>
      isDone ? null : letters[letterIndex].strokes[strokeIndex][dotIndex];

  /// How many dots of a stroke are collected.
  int collected(int letter, int stroke) {
    if (letter > letterIndex) return 0;
    final all = letters[letter].strokes[stroke].length;
    if (letter < letterIndex || stroke < strokeIndex) return all;
    return stroke == strokeIndex ? dotIndex : 0;
  }

  void touchDown(Offset position) {
    _last = position;
    _collect(position);
  }

  void touchMove(Offset position) {
    final from = _last;
    _last = position;
    if (from == null) return;
    // Fill in between samples so quick swipes still hit every dot.
    final distance = (position - from).distance;
    final steps = math.max(1, (distance / 6).ceil());
    for (var i = 1; i <= steps; i++) {
      _collect(Offset.lerp(from, position, i / steps)!);
    }
  }

  void touchUp() => _last = null;

  void reset() {
    letterIndex = strokeIndex = dotIndex = 0;
    _last = null;
    notifyListeners();
  }

  void _collect(Offset position) {
    if (isDone) return;
    // Stay on one stroke per touch sample, so that a single tap cannot run
    // straight on into the next stroke.
    final dots = letters[letterIndex].strokes[strokeIndex];
    var changed = false;
    var progressed = true;
    while (progressed && dotIndex < dots.length) {
      progressed = false;
      // The first dot cannot be skipped: every stroke starts at its start.
      final reach = dotIndex == 0 ? 0 : lookAhead;
      for (var skip = 0; skip <= reach && dotIndex + skip < dots.length; skip++) {
        if ((dots[dotIndex + skip] - position).distance <= tolerance) {
          dotIndex += skip + 1;
          progressed = changed = true;
          break;
        }
      }
    }
    if (!changed) return;
    final finishedLetter = letterIndex;
    var letterDone = false;
    if (dotIndex >= dots.length) {
      dotIndex = 0;
      strokeIndex++;
      if (strokeIndex >= letters[letterIndex].strokes.length) {
        strokeIndex = 0;
        letterIndex++;
        letterDone = true;
      }
    }
    notifyListeners();
    if (letterDone) {
      onLetterDone?.call(finishedLetter);
      if (isDone) onWordDone?.call();
    }
  }
}
