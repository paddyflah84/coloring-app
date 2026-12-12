import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../art/line_art.dart';
import '../art/region_map.dart';
import 'brush.dart';
import 'page_store.dart';

enum Tool { marker, bucket, eraser }

/// One mark on the page: a stroke, or a fill when [path] is null.
///
/// With a [region] it is cut to that area; that is the only difference
/// between the magic marker and drawing freehand.
class CanvasOp {
  CanvasOp.stroke(Offset start, this.width, this.brush, this.region, {required this.erase})
    : path = Path()..moveTo(start.dx, start.dy),
      _start = start,
      _last = start;

  CanvasOp.fill(this.brush, this.region)
    : path = null,
      width = 0,
      erase = false,
      _start = Offset.zero,
      _last = Offset.zero;

  final Path? path;
  final double width;
  final Brush brush;
  final RegionBounds? region;
  final bool erase;
  ui.Image? mask;
  final Offset _start;
  Offset _last;
  bool _moved = false;

  bool get isReady => region == null || mask != null;

  void extend(Offset to) {
    if ((to - _last).distance < 2) return;
    final mid = (_last + to) / 2;
    path!.quadraticBezierTo(_last.dx, _last.dy, mid.dx, mid.dy);
    _last = to;
    _moved = true;
  }

  void draw(Canvas canvas, double size) {
    if (!isReady) return;
    final whole = Rect.fromLTWH(0, 0, size, size);
    final r = region;
    final area = r == null
        ? whole
        : Rect.fromLTWH(r.left * 1.0, r.top * 1.0, r.width * 1.0, r.height * 1.0);
    canvas.save();
    canvas.clipRect(area);
    canvas.saveLayer(
      area,
      Paint()..blendMode = erase ? BlendMode.dstOut : BlendMode.srcOver,
    );
    final paint = erase ? (Paint()..color = const Color(0xFF000000)) : brush.paint();
    if (path == null) {
      canvas.drawRect(area, paint);
    } else if (!_moved) {
      canvas.drawCircle(_start, width / 2, paint);
    } else {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path!, paint);
    }
    if (mask != null) {
      canvas.drawImage(mask!, area.topLeft, Paint()..blendMode = BlendMode.dstIn);
    }
    canvas.restore();
    canvas.restore();
  }
}

/// Holds the colouring for one picture.
///
/// Finished marks are flattened into [base]. Marks on their way there sit in
/// [pending] so they stay visible meanwhile.
class CanvasController extends ChangeNotifier {
  CanvasController(this.art, {this.store, this.pageId, int? size})
    : size = size ?? art.regions.width;

  final LineArt art;
  final PageStore? store;
  final String? pageId;
  final int size;

  static const int maxUndo = 10;

  ui.Image? base;
  final List<CanvasOp> pending = [];
  final List<ui.Image?> _undo = [];
  CanvasOp? _live;
  Future<void> _queue = Future.value();
  Timer? _saveTimer;
  bool _dirty = false;
  bool _disposed = false;

  bool get canUndo => _undo.isNotEmpty;

  /// Completes when every mark so far has been flattened.
  Future<void> get settled => _queue;

  Future<void> restore() async {
    final bytes = await store?.loadPaint(pageId!);
    if (bytes == null || _disposed) return;
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final image = (await codec.getNextFrame()).image;
      if (_disposed || base != null || image.width != size) {
        image.dispose();
        return;
      }
      base = image;
      notifyListeners();
    } catch (e) {
      debugPrint('Saved colouring for $pageId could not be read: $e');
    }
  }

  /// [stayInside] keeps the mark within the area it starts in.
  void begin(Offset at, Tool tool, Brush brush, double width, {required bool stayInside}) {
    end();
    final confined = stayInside || tool == Tool.bucket;
    final label = confined ? art.regions.labelAt(at.dx, at.dy) : 0;
    if (tool == Tool.bucket && label == 0) return;
    final region = label == 0 ? null : art.regions.boundsOf(label);
    final op = tool == Tool.bucket
        ? CanvasOp.fill(brush, region)
        : CanvasOp.stroke(at, width, brush, region, erase: tool == Tool.eraser);
    pending.add(op);
    if (tool != Tool.bucket) _live = op;
    final ready = label == 0
        ? Future<void>.value()
        : art.mask(label).then((m) {
            op.mask = m;
            if (!_disposed) notifyListeners();
          });
    _readyFor[op] = ready;
    if (tool == Tool.bucket) _commit(op);
    notifyListeners();
  }

  final Map<CanvasOp, Future<void>> _readyFor = {};

  void move(Offset to) {
    final op = _live;
    if (op == null) return;
    op.extend(to);
    notifyListeners();
  }

  void end() {
    final op = _live;
    if (op == null) return;
    _live = null;
    _commit(op);
  }

  void _commit(CanvasOp op) {
    final ready = _readyFor.remove(op);
    _queue = _queue.then((_) async {
      await ready;
      if (_disposed) return;
      final next = await _flatten((canvas) {
        _drawBase(canvas);
        op.draw(canvas, size * 1.0);
      });
      if (_disposed) {
        next.dispose();
        return;
      }
      _pushUndo();
      base = next;
      pending.remove(op);
      _changed();
    }).catchError((Object e) {
      // Drop the one mark rather than jam every later one behind it.
      debugPrint('Could not finish a mark: $e');
      pending.remove(op);
      if (!_disposed) notifyListeners();
    });
  }

  void undo() {
    end();
    _queue = _queue.then((_) {
      if (_disposed || _undo.isEmpty) return;
      final old = base;
      base = _undo.removeLast();
      old?.dispose();
      _changed();
    });
  }

  /// Wipes the picture. This can be undone.
  void clear() {
    end();
    _queue = _queue.then((_) {
      if (_disposed || base == null) return;
      _pushUndo();
      base = null;
      _changed();
    });
  }

  void _pushUndo() {
    _undo.add(base);
    if (_undo.length > maxUndo) _undo.removeAt(0)?.dispose();
  }

  void _changed() {
    _dirty = true;
    notifyListeners();
    _saveTimer?.cancel();
    if (store != null) {
      _saveTimer = Timer(const Duration(milliseconds: 1200), save);
    }
  }

  void _drawBase(Canvas canvas) {
    if (base != null) canvas.drawImage(base!, Offset.zero, Paint());
  }

  /// Paints the colouring and outline in canvas pixels.
  void drawAll(Canvas canvas) {
    final whole = Rect.fromLTWH(0, 0, size * 1.0, size * 1.0);
    canvas.drawRect(whole, Paint()..color = const Color(0xFFFFFFFF));
    // A layer of its own, so erasing removes paint and not the paper.
    canvas.saveLayer(whole, Paint());
    _drawBase(canvas);
    for (final op in pending) {
      op.draw(canvas, size * 1.0);
    }
    canvas.restore();
    canvas.drawImage(
      art.outline,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  Future<ui.Image> _flatten(void Function(Canvas) draw, {int? side}) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    if (side != null) canvas.scale(side / size);
    draw(canvas);
    final picture = recorder.endRecording();
    final image = await picture.toImage(side ?? size, side ?? size);
    picture.dispose();
    return image;
  }

  /// Saves now if anything changed.
  Future<void> save() async {
    final s = store, id = pageId;
    _saveTimer?.cancel();
    if (s == null || id == null) return;
    await _queue;
    if (!_dirty || _disposed) return;
    _dirty = false;
    final image = base;
    if (image == null) {
      await s.delete(id);
      return;
    }
    // Work from clones so undo cannot dispose an image mid-save.
    final copy = image.clone();
    final thumb = await _flatten(drawAll, side: 400);
    try {
      final paintBytes = await _png(copy);
      final thumbBytes = await _png(thumb);
      await s.save(id, paintBytes, thumbBytes);
    } catch (e) {
      _dirty = true;
      debugPrint('Could not save $id: $e');
    } finally {
      copy.dispose();
      thumb.dispose();
    }
  }

  /// The finished picture, outlines and all, as PNGs: full size and a
  /// thumbnail. Null when nothing has been painted.
  Future<(Uint8List, Uint8List)?> finished() async {
    end();
    await _queue;
    if (base == null || _disposed) return null;
    final full = await _flatten(drawAll);
    final thumb = await _flatten(drawAll, side: 400);
    try {
      return (await _png(full), await _png(thumb));
    } finally {
      full.dispose();
      thumb.dispose();
    }
  }

  static Future<Uint8List> _png(ui.Image image) async {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    base?.dispose();
    for (final i in _undo) {
      i?.dispose();
    }
    super.dispose();
  }
}
