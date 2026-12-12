import 'dart:io';
import 'dart:ui' as ui;

import 'package:colouring_app/app_settings.dart';
import 'package:colouring_app/art/page_catalog.dart';
import 'package:colouring_app/celebrate/celebration.dart';
import 'package:colouring_app/celebrate/cheer.dart';
import 'package:colouring_app/pages/colouring_page.dart';
import 'package:colouring_app/pages/gallery_page.dart';
import 'package:colouring_app/pages/kept_page.dart';
import 'package:colouring_app/pages/settings_page.dart';
import 'package:colouring_app/paint/canvas_controller.dart';
import 'package:colouring_app/paint/canvas_view.dart';
import 'package:colouring_app/paint/page_store.dart';
import 'package:colouring_app/paint/patterns.dart';
import 'package:colouring_app/trace/trace_controller.dart';
import 'package:colouring_app/trace/word_strip.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Set PREVIEW_DIR (and FONT_DIR) to also save pictures of each screen.
final previewDir = Platform.environment['PREVIEW_DIR'];
final fontDir = Platform.environment['FONT_DIR'];
final shot = GlobalKey();

class SilentCheer extends Cheer {
  SilentCheer(super.settings);
  final heard = <String>[];
  @override
  void letter(String character) => heard.add(character);
  @override
  Future<void> word(String word) async => heard.add('Hooray! $word!');
  @override
  Future<void> say(String word) async => heard.add('Say $word');
  @override
  Future<void> saved() async => heard.add('Saved');
}

TraceController currentTrace(WidgetTester tester) =>
    tester.widget<WordStrip>(find.byType(WordStrip).last).controller;

/// Traces every stroke of the word on screen, as a finger would.
Future<void> traceCurrentWord(WidgetTester tester) async {
  final strip = find.byType(WordStrip).last;
  final trace = tester.widget<WordStrip>(strip).controller;
  final box = tester.getRect(strip);
  final fit = WordFit(box.size, trace);
  for (final letter in trace.letters) {
    for (final stroke in letter.strokes) {
      final finger = await tester.startGesture(box.topLeft + fit.toScreen(stroke.first));
      for (final d in stroke.skip(1)) {
        await finger.moveTo(box.topLeft + fit.toScreen(d));
      }
      await finger.up();
    }
  }
  expect(trace.isDone, isTrue, reason: trace.word);
}

Future<void> waitForNextWord(WidgetTester tester) async {
  for (var i = 0; i < 140; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
}

Future<void> snap(WidgetTester tester, String name) async {
  if (previewDir == null) return;
  await tester.runAsync(() async {
    final boundary = shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    await File('$previewDir/screen_$name.png').writeAsBytes(png!.buffer.asUint8List());
  });
}

/// Lets real async work (decoding, isolates, files) finish between frames.
Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

void main() {
  late Directory folder;
  late AppSettings settings;
  late SilentCheer cheer;

  Future<void> start(WidgetTester tester, Widget Function() home, {bool tablet = false}) async {
    if (tablet) {
      // Pixel Tablet on its side: 2560 x 1600 at 2.
      tester.view.physicalSize = const Size(2560, 1600);
      tester.view.devicePixelRatio = 2;
    } else {
      // Pixel 6a: 1080 x 2400 at 2.625, with its camera cut-out.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      tester.view.padding = const FakeViewPadding(top: 128);
    }
    addTearDown(tester.view.reset);
    // Cached loads belong to the previous test's clock and would never finish.
    rootBundle.clear();
    await tester.runAsync(() async {
      if (fontDir != null) {
        for (final (family, file) in [
          ('MaterialIcons', 'MaterialIcons-Regular.otf'),
          ('Roboto', 'Roboto-Regular.ttf'),
        ]) {
          final bytes = await File('$fontDir/$file').readAsBytes();
          await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
        }
      }
      await PatternLibrary.load();
      folder = await Directory.systemTemp.createTemp('colouring_screens');
      SharedPreferences.setMockInitialValues({});
      settings = AppSettings(await SharedPreferences.getInstance());
      cheer = SilentCheer(settings);
    });
    addTearDown(() async {
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        // Windows may still hold a file open; it is only a temp folder.
      }
    });
    await tester.pumpWidget(RepaintBoundary(
      key: shot,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6C5CE7)),
          scaffoldBackgroundColor: const Color(0xFFFFF6E5),
        ),
        home: home(),
      ),
    ));
    await settle(tester);
  }

  ColouringPage lion() => ColouringPage(
    page: ArtPage('assets/pages/zoo/lion.svg'),
    settings: settings,
    store: PageStore(folder),
    cheer: cheer,
  );

  CanvasController canvasOf(WidgetTester tester) =>
      tester.widget<CanvasView>(find.byType(CanvasView)).controller;

  testWidgets('colour the lion, then trace its word', (tester) async {
    await start(tester, lion);
    final rect = tester.getRect(find.byType(CanvasView));
    Offset on(double x, double y) => rect.topLeft + Offset(x, y) * (rect.width / 1000);

    Future<void> fill(String brush, double x, double y) async {
      final swatch = find.bySemanticsLabel(brush);
      await tester.tap(swatch);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tapAt(on(x, y));
      await settle(tester, rounds: 3);
    }

    // The brush is ready to use straight away; the bucket has to be chosen.
    expect(tester.widget<CanvasView>(find.byType(CanvasView)).tool, Tool.marker);
    await tester.tap(find.bySemanticsLabel('Fill'));
    await tester.pump();
    await fill('Orange', 500, 170);
    await fill('Yellow', 500, 270);
    await fill('Night sky', 250, 60);
    await fill('Hearts', 100, 960);
    await fill('Polka dots', 500, 800);
    expect(canvasOf(tester).base, isNotNull);

    await tester.tap(find.bySemanticsLabel('Marker'));
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Red'));
    await tester.pump(const Duration(milliseconds: 200));
    final pen = await tester.startGesture(on(330, 750));
    for (var x = 340.0; x < 900; x += 20) {
      await pen.moveTo(on(x, 750));
    }
    await pen.up();
    await settle(tester, rounds: 4);
    await snap(tester, 'coloured');

    final strip = find.byType(WordStrip);
    final trace = tester.widget<WordStrip>(strip).controller;
    final box = tester.getRect(strip);
    final fit = WordFit(box.size, trace);
    for (var i = 0; i < trace.letters.length; i++) {
      for (final stroke in trace.letters[i].strokes) {
        final finger = await tester.startGesture(box.topLeft + fit.toScreen(stroke.first));
        for (final d in stroke.skip(1)) {
          await finger.moveTo(box.topLeft + fit.toScreen(d));
        }
        await finger.up();
      }
      await tester.pump(const Duration(milliseconds: 16));
      for (var k = 0; k < 8; k++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      if (i == 1) await snap(tester, 'letter');
    }
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await snap(tester, 'hooray');
    expect(cheer.heard, ['L', 'i', 'o', 'Hooray! Lion!']);

    // The next word arrives by itself and is read out.
    await waitForNextWord(tester);
    expect(currentTrace(tester).word, 'Mane');
    expect(cheer.heard.last, 'Say Mane');
    expect(find.bySemanticsLabel('Trace again'), findsNothing);
    await snap(tester, 'next_word');

    // Through every word to the end, then start again.
    final words = <String>['Lion', 'Mane'];
    while (find.bySemanticsLabel('Trace again').evaluate().isEmpty) {
      await traceCurrentWord(tester);
      await waitForNextWord(tester);
      if (find.bySemanticsLabel('Trace again').evaluate().isEmpty) {
        words.add(currentTrace(tester).word);
      }
    }
    // Five words, then it is finished: the last one stays traced.
    expect(words, ['Lion', 'Mane', 'Roar', 'Paw', 'Tail']);
    expect(find.bySemanticsLabel('Word 5 of 5'), findsOneWidget);
    for (var i = 0; i < 200; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(currentTrace(tester).word, 'Tail');
    expect(currentTrace(tester).isDone, isTrue);
    await tester.tap(find.bySemanticsLabel('Trace again'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(currentTrace(tester).word, 'Lion');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a second finger does nothing', (tester) async {
    await start(tester, lion);
    final rect = tester.getRect(find.byType(CanvasView));
    await tester.tap(find.bySemanticsLabel('Marker'));
    await tester.pump();
    final first = await tester.startGesture(rect.center);
    final palm = await tester.startGesture(rect.topLeft + const Offset(20, 20));
    expect(canvasOf(tester).pending.length, 1);
    await palm.up();
    await first.up();
    await settle(tester, rounds: 4);
    expect(canvasOf(tester).base, isNotNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a tablet on its side puts the word beside a big picture', (tester) async {
    await start(tester, lion, tablet: true);
    final picture = tester.getRect(find.byType(CanvasView));
    final word = tester.getRect(find.byType(WordStrip));
    final marker = tester.getRect(find.bySemanticsLabel('Marker'));
    final red = tester.getRect(find.bySemanticsLabel('Red'));
    // Most of the screen's height, not the 0.46 an upright layout gives.
    expect(picture.height, greaterThan(800 * 0.7));
    expect(word.left, greaterThanOrEqualTo(picture.right));
    expect(marker.right, lessThanOrEqualTo(picture.left));
    expect(red.top, greaterThanOrEqualTo(picture.bottom));
    expect(red.right, lessThanOrEqualTo(word.left));
    await snap(tester, 'tablet');

    // Tracing still works where the word now sits.
    await traceCurrentWord(tester);
    for (var i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(cheer.heard.last, 'Hooray! Lion!');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping the bin clears the picture for good, and undo restores it', (tester) async {
    await start(tester, () => GalleryPage(
      settings: settings, store: PageStore(folder), cheer: cheer));
    Future<void> open() async {
      await tester.tap(find.bySemanticsLabel('Boat'));
      await settle(tester);
    }
    Future<void> goHome() async {
      await tester.tap(find.bySemanticsLabel('Home'));
      await settle(tester, rounds: 25);
    }
    final saved = File('${folder.path}/boat.paint.png');
    final bin = find.bySemanticsLabel('Start again');

    // Colour it and leave, so the bin is tried on a restored picture.
    await open();
    await tester.tapAt(tester.getCenter(find.byType(CanvasView)));
    await settle(tester, rounds: 4);
    await goHome();
    expect(saved.existsSync(), isTrue);

    await open();
    expect(canvasOf(tester).base, isNotNull);
    await tester.tap(bin);
    await settle(tester, rounds: 3);
    expect(canvasOf(tester).base, isNull);
    await tester.tap(find.bySemanticsLabel('Undo'));
    await settle(tester, rounds: 3);
    expect(canvasOf(tester).base, isNotNull);
    await tester.tap(bin);
    await settle(tester, rounds: 3);
    await goHome();
    expect(saved.existsSync(), isFalse);

    await open();
    expect(canvasOf(tester).base, isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Done keeps a copy in My pictures, and only a long hold deletes it', (tester) async {
    await start(tester, () => GalleryPage(
      settings: settings, store: PageStore(folder), cheer: cheer));
    final done = find.byWidgetPredicate((w) => w is BigButton && w.label == 'Done');
    Future<List<KeptPicture>> kept() async =>
        (await tester.runAsync(() => PageStore(folder).listKept()))!;

    await tester.tap(find.bySemanticsLabel('Boat'));
    await settle(tester);
    expect(tester.widget<BigButton>(done).onTap, isNull, reason: 'nothing painted yet');
    await tester.tapAt(tester.getCenter(find.byType(CanvasView)));
    await settle(tester, rounds: 4);
    await tester.tap(done);
    await settle(tester, rounds: 25);
    expect(cheer.heard, contains('Saved'));
    expect(canvasOf(tester).base, isNull, reason: 'a fresh page');
    expect((await kept()).map((k) => k.pageId), ['boat']);
    await snap(tester, 'kept');

    await tester.tap(find.bySemanticsLabel('Home'));
    await settle(tester, rounds: 25);
    final tab = find.bySemanticsLabel('My pictures');
    await tester.ensureVisible(tab);
    await tester.tap(tab);
    await settle(tester, rounds: 4);
    await snap(tester, 'my_pictures');
    await tester.tap(find.bySemanticsLabel('My Boat'));
    await settle(tester, rounds: 6);
    expect(find.byType(KeptPage), findsOneWidget);
    await snap(tester, 'kept_page');

    // A quick tap does nothing; three seconds' hold deletes.
    final bin = find.bySemanticsLabel('Grown-ups: hold to delete');
    await tester.tap(bin);
    await settle(tester, rounds: 3);
    expect(find.byType(KeptPage), findsOneWidget);
    final finger = await tester.startGesture(tester.getCenter(bin));
    for (var i = 0; i < 32; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await finger.up();
    await settle(tester, rounds: 8);
    expect(await kept(), isEmpty, reason: 'file deleted');
    await settle(tester, rounds: 6);
    expect(find.byType(KeptPage), findsNothing);
    expect(find.text('Colour a picture, then tap the star to keep it here.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a kept picture saves to the phone once', (tester) async {
    await start(tester, () => const SizedBox());
    final store = PageStore(folder);
    final keptPicture = (await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(const Color(0xFFFF8800), BlendMode.src);
      final image = await recorder.endRecording().toImage(8, 8);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      return store.keep('lion', png, png);
    }))!;
    final saves = <String>[];
    var fail = true;
    await tester.pumpWidget(MaterialApp(
      home: KeptPage(
        kept: keptPicture,
        store: store,
        saveToPhone: (png, name) async {
          if (fail) throw StateError('no room');
          saves.add(name);
        },
      ),
    ));
    await settle(tester, rounds: 4);

    // A failure says so, and the button can be tried again.
    await tester.tap(find.bySemanticsLabel('Save to phone'));
    await settle(tester, rounds: 3);
    expect(find.text("Couldn't save to the phone"), findsOneWidget);
    fail = false;
    await tester.tap(find.bySemanticsLabel('Save to phone'));
    await settle(tester, rounds: 3);
    expect(saves, [keptPicture.id]);
    await tester.tap(find.bySemanticsLabel('Saved to phone'));
    await settle(tester, rounds: 3);
    expect(saves, hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('big kids have no bucket and draw over lines', (tester) async {
    await start(tester, () {
      settings.mode = AgeMode.big;
      return lion();
    });
    expect(find.bySemanticsLabel('Fill'), findsNothing);
    expect(tester.widget<CanvasView>(find.byType(CanvasView)).stayInside, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('little ones can paint over the lines and keep their helpers', (tester) async {
    await start(tester, () {
      settings.stayInside = false;
      return lion();
    });
    expect(settings.mode, AgeMode.little);
    expect(tester.widget<CanvasView>(find.byType(CanvasView)).stayInside, isFalse);
    expect(find.bySemanticsLabel('Fill'), findsOneWidget);
    expect(settings.traceTolerance, 26);

    // A brush stroke from the face runs straight across the outlines.
    final canvas = canvasOf(tester);
    final rect = tester.getRect(find.byType(CanvasView));
    Offset on(double x, double y) => rect.topLeft + Offset(x, y) * (rect.width / 1000);
    await tester.tap(find.bySemanticsLabel('Marker'));
    await tester.pump();
    final pen = await tester.startGesture(on(500, 420));
    for (var x = 520.0; x <= 950; x += 20) {
      await pen.moveTo(on(x, 420));
    }
    await pen.up();
    await settle(tester, rounds: 4);
    final pixels = await tester.runAsync(() => canvas.base!.toByteData());
    int alphaAt(double x, double y) {
      final s = canvas.size / 1000;
      return pixels!.getUint8((((y * s).round() * canvas.size) + (x * s).round()) * 4 + 3);
    }
    expect(alphaAt(560, 420), 255, reason: 'face');
    expect(alphaAt(900, 420), 255, reason: 'sky, past the mane and outline');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('gallery opens a picture, keeps the colouring, comes home', (tester) async {
    await start(tester, () => GalleryPage(
      settings: settings, store: PageStore(folder), cheer: cheer));
    await snap(tester, 'gallery');
    await tester.tap(find.bySemanticsLabel('Boat'));
    await settle(tester);
    final rect = tester.getRect(find.byType(CanvasView));
    await tester.tapAt(rect.topLeft + const Offset(150, 20));
    await settle(tester, rounds: 4);
    // The back gesture is ignored.
    await tester.binding.handlePopRoute();
    await settle(tester, rounds: 4);
    expect(find.byType(CanvasView), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Home'));
    await settle(tester, rounds: 60);
    expect(find.byType(CanvasView), findsNothing);
    expect(File('${folder.path}/boat.paint.png').existsSync(), isTrue);
    // The gallery now shows the coloured-in version.
    expect(
      find.descendant(of: find.bySemanticsLabel('Boat'), matching: find.byType(Image)),
      findsOneWidget,
    );
    await snap(tester, 'gallery_after');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sections show only their own pictures', (tester) async {
    await start(tester, () => GalleryPage(
      settings: settings, store: PageStore(folder), cheer: cheer));
    // The ribbon is wider than a phone, so later tabs are scrolled to.
    Future<void> openTab(String name) async {
      final tab = find.bySemanticsLabel('$name pictures');
      await tester.ensureVisible(tab);
      await tester.pump();
      await tester.tap(tab);
      await settle(tester, rounds: 4);
    }

    await openTab('Trains');
    expect(find.bySemanticsLabel('Bridge'), findsOneWidget);
    expect(find.bySemanticsLabel('Boat'), findsNothing);
    await snap(tester, 'trains');
    await openTab('Zoo');
    expect(find.bySemanticsLabel('Lion'), findsOneWidget);
    expect(find.bySemanticsLabel('Bridge'), findsNothing);
    await openTab('Farm');
    expect(find.bySemanticsLabel('Cow'), findsOneWidget);
    expect(find.bySemanticsLabel('Lion'), findsNothing);
    await snap(tester, 'farm');
    await openTab('Pond');
    expect(find.bySemanticsLabel('Duck'), findsOneWidget);
    expect(find.bySemanticsLabel('Cow'), findsNothing);
    await openTab('All');
    expect(find.bySemanticsLabel('Ambulance'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  for (final (name, capital) in [('fire_engine', 70), ('ambulance', 75), ('helicopter', 70)]) {
    testWidgets('$name traces over two lines with big letters', (tester) async {
      await start(tester, () => ColouringPage(
        page: ArtPage('assets/pages/machines/$name.svg'),
        settings: settings, store: PageStore(folder), cheer: cheer));
      final strip = find.byType(WordStrip);
      final trace = tester.widget<WordStrip>(strip).controller;
      final box = tester.getRect(strip);
      final fit = WordFit(box.size, trace);
      expect(trace.lineCount, 2);
      expect(fit.scale * 100, greaterThan(capital));
      for (final l in trace.letters) {
        for (final d in l.strokes.expand((s) => s)) {
          expect((Offset.zero & box.size).contains(fit.toScreen(d)), isTrue, reason: l.character);
        }
      }
      await snap(tester, name);
      for (final l in trace.letters) {
        for (final stroke in l.strokes) {
          final finger = await tester.startGesture(box.topLeft + fit.toScreen(stroke.first));
          for (final d in stroke.skip(1)) {
            await finger.moveTo(box.topLeft + fit.toScreen(d));
          }
          await finger.up();
        }
      }
      expect(trace.isDone, isTrue);
      expect(cheer.heard.last, startsWith('Hooray!'));
      for (var i = 0; i < 200; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('settings need a three second hold', (tester) async {
    await start(tester, () => GalleryPage(
      settings: settings, store: PageStore(folder), cheer: cheer));
    final gear = find.byType(HoldButton);
    await tester.tap(gear);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(SettingsPage), findsNothing);
    final hold = await tester.startGesture(tester.getCenter(gear));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3100));
    await hold.up();
    await settle(tester, rounds: 8);
    expect(find.byType(SettingsPage), findsOneWidget);
    await snap(tester, 'settings');
    expect(settings.stayInside, isTrue);
    await tester.tap(find.text('Stay inside the lines'));
    await tester.pump();
    expect(settings.stayInside, isFalse);
    expect(settings.mode, AgeMode.little);
    await tester.tap(find.text('Big kids'));
    await tester.pump();
    expect(settings.fillBucket, isFalse);
    expect(settings.stayInside, isFalse);
    await tester.tap(find.text('Little ones'));
    await tester.pump();
    // Switching mode puts the switches back to that mode's defaults.
    expect(settings.stayInside, isTrue);
    expect(settings.fillBucket, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('effects finish by themselves', (tester) async {
    final key = GlobalKey<CelebrationOverlayState>();
    await tester.pumpWidget(MaterialApp(
      home: CelebrationOverlay(key: key, child: const SizedBox.expand())));
    key.currentState!.letter(const Offset(50, 50));
    key.currentState!.word('Hooray!');
    await tester.pumpAndSettle(const Duration(milliseconds: 40));
  });
}
