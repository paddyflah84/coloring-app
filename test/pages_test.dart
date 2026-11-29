import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:colouring_app/art/line_art.dart';
import 'package:colouring_app/art/page_catalog.dart';
import 'package:colouring_app/trace/letters.dart';
import 'package:flutter_test/flutter_test.dart';

/// Set PREVIEW_DIR to also write each page with its areas tinted.
final previewDir = Platform.environment['PREVIEW_DIR'];

/// Points inside the main parts of each starter picture (1000 x 1000 units).
const subject = <String, List<(double, double)>>{
  'boat': [(600, 400), (400, 400), (500, 300), (500, 730), (580, 160)],
  'bus': [(300, 300), (500, 590), (560, 805), (680, 600), (860, 420)],
  'car': [(400, 450), (600, 450), (300, 620), (285, 775), (715, 775)],
  'cat': [(500, 250), (285, 250), (380, 750), (500, 770), (855, 700)],
  'dog': [(350, 400), (200, 350), (780, 350), (500, 850), (400, 750)],
  'duck': [(580, 400), (300, 720), (450, 700), (850, 370), (640, 150)],
  'fish': [(200, 550), (400, 600), (650, 500), (850, 500), (550, 250)],
  'frog': [(500, 330), (500, 750), (320, 600), (350, 180), (200, 750)],
  'house': [(300, 750), (500, 230), (450, 700), (500, 950), (700, 250)],
  'lion': [(500, 260), (500, 180), (340, 600), (500, 800), (842, 580)],
  'rocket': [(500, 200), (500, 560), (290, 680), (700, 680), (500, 920)],
  'tree': [(500, 400), (440, 700), (330, 330), (760, 900)],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('words come from file names', () {
    expect(ArtPage('assets/pages/animals/lion.svg').word, 'Lion');
    expect(ArtPage('assets/pages/animals/lion.svg').section, 'animals');
    expect(ArtPage('assets/pages/house.svg').section, isNull);
    expect(ArtPage('assets/pages/ice_cream.png').word, 'Ice cream');
  });

  test('every shipped picture can be coloured and traced', () async {
    final pages = await loadCatalog();
    expect(pages.length, greaterThanOrEqualTo(37));
    // Saved colouring is kept by name, so names must not clash.
    expect(pages.map((p) => p.id).toSet().length, pages.length);
    for (final page in pages) {
      final art = await LineArt.load(page);
      final m = art.regions;
      if (previewDir != null) await _preview(page, art);
      expect(m.count, greaterThanOrEqualTo(8), reason: page.id);
      // Points on the subject must never share the sky's area, which is what
      // a leaking outline would cause.
      final sky = m.labelAt(8, 8);
      for (final (x, y) in subject[page.id] ?? const <(double, double)>[]) {
        const scale = kCanvasSize / 1000;
        expect(m.labelAt(x * scale, y * scale), isNot(sky),
            reason: '${page.id} leaks at $x, $y');
      }
      for (final ch in page.word.replaceAll(' ', '').split('')) {
        expect(kLetters.containsKey(ch), isTrue, reason: '${page.id}: $ch');
      }
      // ignore: avoid_print
      print('${page.id}: ${m.count} areas, smallest '
          '${m.regions.map((r) => r.area).reduce((a, b) => a < b ? a : b)}px');
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}

Future<void> _preview(ArtPage page, LineArt art) async {
  final m = art.regions;
  final rgba = Uint8List(m.labels.length * 4);
  for (var i = 0; i < m.labels.length; i++) {
    final l = m.labels[i];
    rgba[i * 4] = 90 + (l * 67) % 165;
    rgba[i * 4 + 1] = 90 + (l * 113) % 165;
    rgba[i * 4 + 2] = 90 + (l * 41) % 165;
    rgba[i * 4 + 3] = 255;
  }
  final tint = await imageFromRgba(rgba, m.width, m.height);
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder)..scale(1 / 3);
  canvas.drawImage(tint, ui.Offset.zero, ui.Paint());
  canvas.drawImage(art.outline, ui.Offset.zero,
      ui.Paint()..filterQuality = ui.FilterQuality.medium);
  final image = await recorder.endRecording().toImage(400, 400);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  await File('$previewDir/${page.id}.png').writeAsBytes(png!.buffer.asUint8List());
}
