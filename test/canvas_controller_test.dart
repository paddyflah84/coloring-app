import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:colouring_app/art/line_art.dart';
import 'package:colouring_app/paint/brush.dart';
import 'package:colouring_app/paint/canvas_controller.dart';
import 'package:colouring_app/paint/page_store.dart';
import 'package:colouring_app/paint/patterns.dart';
import 'package:flutter_test/flutter_test.dart';

const n = 200;
const red = Brush.color('red', ui.Color(0xFFFF0000));

/// A page split down the middle by a 6px line.
Future<LineArt> halves() {
  final lum = Uint8List(n * n)..fillRange(0, n * n, 255);
  for (var y = 0; y < n; y++) {
    for (var x = 97; x < 103; x++) {
      lum[y * n + x] = 0;
    }
  }
  return LineArt.fromLuminance(lum, n);
}

Future<int> alphaAt(CanvasController c, int x, int y) async {
  final image = c.base;
  if (image == null) return 0;
  final data = await image.toByteData();
  return data!.getUint8((y * n + x) * 4 + 3);
}

void swipe(CanvasController c, Tool tool, {required bool stayInside}) {
  c.begin(const ui.Offset(20, 100), tool, red, 30, stayInside: stayInside);
  for (var x = 30.0; x <= 180; x += 10) {
    c.move(ui.Offset(x, 100));
  }
  c.end();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('magic marker never paints another area', () async {
    final c = CanvasController(await halves());
    swipe(c, Tool.marker, stayInside: true);
    await c.settled;
    expect(await alphaAt(c, 60, 100), 255);
    for (var x = 103; x < n; x += 4) {
      expect(await alphaAt(c, x, 100), 0, reason: 'x=$x');
    }
  });

  test('freehand marker crosses the line', () async {
    final c = CanvasController(await halves());
    swipe(c, Tool.marker, stayInside: false);
    await c.settled;
    expect(await alphaAt(c, 60, 100), 255);
    expect(await alphaAt(c, 150, 100), 255);
  });

  test('a tap leaves a dot', () async {
    final c = CanvasController(await halves());
    c.begin(const ui.Offset(50, 50), Tool.marker, red, 30, stayInside: true);
    c.end();
    await c.settled;
    expect(await alphaAt(c, 50, 50), 255);
    expect(await alphaAt(c, 50, 90), 0);
  });

  test('bucket fills the whole area and only that area', () async {
    final c = CanvasController(await halves());
    c.begin(const ui.Offset(150, 20), Tool.bucket, red, 0, stayInside: false);
    await c.settled;
    expect(await alphaAt(c, 199, 199), 255);
    expect(await alphaAt(c, 103, 0), 255);
    expect(await alphaAt(c, 20, 20), 0);
  });

  test('every pattern fills', () async {
    await PatternLibrary.load();
    for (final b in kPatternBrushes) {
      final c = CanvasController(await halves());
      c.begin(const ui.Offset(150, 20), Tool.bucket, b, 0, stayInside: true);
      await c.settled;
      expect(await alphaAt(c, 170, 120), 255, reason: b.name);
    }
  });

  test('rubber removes paint, within the area in magic mode', () async {
    final c = CanvasController(await halves());
    c.begin(const ui.Offset(20, 20), Tool.bucket, red, 0, stayInside: true);
    c.begin(const ui.Offset(150, 20), Tool.bucket, red, 0, stayInside: true);
    swipe(c, Tool.eraser, stayInside: true);
    await c.settled;
    expect(await alphaAt(c, 60, 100), 0);
    expect(await alphaAt(c, 60, 20), 255);
    expect(await alphaAt(c, 150, 100), 255);
  });

  test('undo steps back, and clear can be undone', () async {
    final c = CanvasController(await halves());
    c.begin(const ui.Offset(20, 20), Tool.bucket, red, 0, stayInside: true);
    c.begin(const ui.Offset(150, 20), Tool.bucket, red, 0, stayInside: true);
    await c.settled;
    c.clear();
    await c.settled;
    expect(c.base, isNull);
    c.undo();
    await c.settled;
    expect(await alphaAt(c, 150, 20), 255);
    c.undo();
    await c.settled;
    expect(await alphaAt(c, 150, 20), 0);
    expect(await alphaAt(c, 20, 20), 255);
    c.undo();
    await c.settled;
    expect(c.base, isNull);
    expect(c.canUndo, isFalse);
  });

  test('undo history is limited', () async {
    final c = CanvasController(await halves());
    for (var i = 0; i < 15; i++) {
      c.begin(const ui.Offset(20, 20), Tool.bucket, red, 0, stayInside: true);
    }
    await c.settled;
    var steps = 0;
    while (c.canUndo) {
      c.undo();
      await c.settled;
      steps++;
    }
    expect(steps, CanvasController.maxUndo);
  });

  test('colouring is saved, restored, and removed when cleared', () async {
    final folder = await Directory.systemTemp.createTemp('colouring_test');
    addTearDown(() => folder.delete(recursive: true));
    final store = PageStore(folder);

    final first = CanvasController(await halves(), store: store, pageId: 'x');
    first.begin(const ui.Offset(20, 20), Tool.bucket, red, 0, stayInside: true);
    await first.save();
    expect(await store.loadThumb('x'), isNotNull);

    final second = CanvasController(await halves(), store: store, pageId: 'x');
    await second.restore();
    expect(await alphaAt(second, 20, 20), 255);
    expect(await alphaAt(second, 150, 20), 0);
    second.clear();
    await second.save();
    expect(await store.loadPaint('x'), isNull);
    expect(await store.loadThumb('x'), isNull);
  });
}
