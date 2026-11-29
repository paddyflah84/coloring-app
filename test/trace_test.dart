import 'package:colouring_app/trace/letters.dart';
import 'package:colouring_app/trace/trace_controller.dart';
import 'package:flutter_test/flutter_test.dart';

/// Traces every stroke properly, lifting between strokes.
void traceAll(TraceController t) {
  for (final letter in t.letters) {
    for (final stroke in letter.strokes) {
      t.touchDown(stroke.first);
      for (final d in stroke.skip(1)) {
        t.touchMove(d);
      }
      t.touchUp();
    }
  }
}

void main() {
  test('has all 52 letters, drawn within their own box', () {
    const all = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';
    for (final ch in all.split('')) {
      final letter = kLetters[ch];
      expect(letter, isNotNull, reason: ch);
      for (final s in letter!.strokes) {
        for (final d in sampleStroke(s)) {
          expect(d.dx, inInclusiveRange(-2, letter.width + 2), reason: ch);
          expect(d.dy, inInclusiveRange(kLetterTop, kLetterBottom), reason: ch);
        }
      }
    }
  });

  for (final tolerance in [15.0, 26.0]) {
    test('every letter can be completed (tolerance $tolerance)', () {
      for (final ch in kLetters.keys) {
        var letters = 0, words = 0;
        final t = TraceController(ch, tolerance: tolerance)
          ..onLetterDone = ((_) => letters++)
          ..onWordDone = (() => words++);
        traceAll(t);
        expect(t.isDone, isTrue, reason: ch);
        expect((letters, words), (1, 1), reason: ch);
      }
    });
  }

  test('word fires each letter in order, then the word once', () {
    final events = <String>[];
    final t = TraceController('Lion', tolerance: 26);
    t.onLetterDone = (i) => events.add(t.letters[i].character);
    t.onWordDone = () => events.add('!');
    traceAll(t);
    expect(events, ['L', 'i', 'o', 'n', '!']);
    traceAll(t);
    expect(events.length, 5);
  });

  test('a stroke must begin at its start', () {
    final t = TraceController('L', tolerance: 15);
    t.touchDown(t.letters[0].strokes[0].last);
    expect(t.collected(0, 0), 0);
  });

  test('cannot jump from the start to the end', () {
    final t = TraceController('L', tolerance: 15);
    t.touchDown(t.letters[0].strokes[0].first);
    t.touchUp();
    t.touchDown(t.letters[0].strokes[0].last);
    expect(t.isDone, isFalse);
  });

  test('lifting off keeps progress', () {
    final t = TraceController('L', tolerance: 15);
    final s = t.letters[0].strokes[0];
    t.touchDown(s[0]);
    t.touchMove(s[4]);
    t.touchUp();
    final before = t.collected(0, 0);
    expect(before, greaterThanOrEqualTo(5));
    t.touchDown(const Offset(-500, -500));
    t.touchUp();
    expect(t.collected(0, 0), before);
  });

  test('one tap cannot finish a round letter', () {
    final t = TraceController('o', tolerance: 26);
    t.touchDown(t.letters[0].strokes[0].first);
    expect(t.isDone, isFalse);
  });

  test('spaces and unknown characters are skipped', () {
    final t = TraceController('Ice cream 2', tolerance: 26);
    expect(t.letters.map((l) => l.character).join(), 'Icecream');
  });

  test('only long words are split, in a sensible place', () {
    expect(splitWord('Lion'), ['Lion']);
    expect(splitWord('Monorail'), ['Monorail']);
    expect(splitWord('Ambulance'), ['Ambu', 'lance']);
    expect(splitWord('Helicopter'), ['Heli', 'copter']);
    expect(splitWord('Fire engine'), ['Fire', 'engine']);
    expect(splitWord('Hippopotamus').join(), 'Hippopotamus');
    expect(splitWord('Hippopotamus').length, 2);
  });

  test('two lines keep writing order and do not overlap', () {
    final t = TraceController('Fire engine', tolerance: 26);
    expect(t.letters.map((l) => l.character).join(), 'Fireengine');
    final first = t.letters.take(4).expand((l) => l.strokes).expand((s) => s);
    final second = t.letters.skip(4).expand((l) => l.strokes).expand((s) => s);
    final lowest = first.map((d) => d.dy).reduce((a, b) => a > b ? a : b);
    final highest = second.map((d) => d.dy).reduce((a, b) => a < b ? a : b);
    expect(highest, greaterThan(lowest));
    traceAll(t);
    expect(t.isDone, isTrue);
  });

  test('reset starts over', () {
    final t = TraceController('Cat', tolerance: 26);
    traceAll(t);
    t.reset();
    expect(t.isDone, isFalse);
    expect(t.collected(0, 0), 0);
  });
}
