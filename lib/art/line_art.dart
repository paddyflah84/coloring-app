import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'page_catalog.dart';
import 'region_map.dart';

/// Side of the square working canvas, in pixels.
const int kCanvasSize = 1200;

/// A drawing ready for colouring: its outline as a transparent image, and the
/// map of areas inside that outline.
class LineArt {
  LineArt({required this.outline, required this.regions});

  final ui.Image outline;
  final RegionMap regions;
  final Map<int, Future<ui.Image>> _masks = {};

  static Future<LineArt> load(ArtPage page) async {
    final flat = await _rasterise(page);
    final bytes = await flat.toByteData(format: ui.ImageByteFormat.rawRgba);
    flat.dispose();
    return fromLuminance(_luminance(bytes!.buffer.asUint8List()), kCanvasSize);
  }

  static Future<LineArt> fromLuminance(Uint8List lum, int size) async {
    final regions = await compute(_computeRegions, (lum, size));
    final outline = await imageFromRgba(_outlinePixels(lum), size, size);
    return LineArt(outline: outline, regions: regions);
  }

  /// Mask image covering the region's bounds. Cached.
  Future<ui.Image> mask(int label) => _masks.putIfAbsent(label, () {
    final b = regions.boundsOf(label);
    return imageFromRgba(regions.maskPixels(label), b.width, b.height);
  });

  void dispose() {
    outline.dispose();
    for (final m in _masks.values) {
      m.then((i) => i.dispose());
    }
    _masks.clear();
  }

  static Future<ui.Image> _rasterise(ArtPage page) async {
    const side = kCanvasSize * 1.0;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawRect(
      const ui.Rect.fromLTWH(0, 0, side, side),
      ui.Paint()..color = const ui.Color(0xFFFFFFFF),
    );
    void fit(double w, double h) {
      final scale = side / (w > h ? w : h);
      canvas.translate((side - w * scale) / 2, (side - h * scale) / 2);
      canvas.scale(scale);
    }

    VoidCallback cleanUp;
    if (page.isSvg) {
      final source = await rootBundle.loadString(page.asset);
      final info = await vg.loadPicture(SvgStringLoader(source), null);
      fit(info.size.width, info.size.height);
      canvas.clipRect(ui.Offset.zero & info.size);
      canvas.drawPicture(info.picture);
      cleanUp = info.picture.dispose;
    } else {
      final data = await rootBundle.load(page.asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      fit(image.width.toDouble(), image.height.toDouble());
      canvas.drawImage(
        image,
        ui.Offset.zero,
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      cleanUp = image.dispose;
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(kCanvasSize, kCanvasSize);
    picture.dispose();
    cleanUp();
    return image;
  }
}

RegionMap _computeRegions((Uint8List, int) args) =>
    RegionMap.compute(args.$1, args.$2, args.$2);

Uint8List _luminance(Uint8List rgba) {
  final out = Uint8List(rgba.length ~/ 4);
  for (var i = 0, j = 0; i < out.length; i++, j += 4) {
    out[i] = (rgba[j] * 299 + rgba[j + 1] * 587 + rgba[j + 2] * 114) ~/ 1000;
  }
  return out;
}

/// Black ink with alpha from darkness. Near-white becomes fully clear and
/// near-black fully solid, which cleans up compression noise in photos of art.
Uint8List _outlinePixels(Uint8List lum) {
  final out = Uint8List(lum.length * 4);
  for (var i = 0; i < lum.length; i++) {
    out[i * 4 + 3] = ((235 - lum[i]) * 255 ~/ 175).clamp(0, 255);
  }
  return out;
}

Future<ui.Image> imageFromRgba(Uint8List pixels, int width, int height) {
  final done = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    done.complete,
  );
  return done.future;
}
