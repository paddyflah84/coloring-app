import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

/// Keeps each picture's colouring on the device, as a full-size paint layer
/// plus a small finished thumbnail for the gallery.
class PageStore {
  PageStore(this.folder);

  final Directory folder;

  static Future<PageStore> open() async {
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory('${docs.path}/colouring');
    await folder.create(recursive: true);
    return PageStore(folder);
  }

  File _paint(String id) => File('${folder.path}/$id.paint.png');
  File _thumb(String id) => File('${folder.path}/$id.thumb.png');

  Future<Uint8List?> loadPaint(String id) => _read(_paint(id));
  Future<Uint8List?> loadThumb(String id) => _read(_thumb(id));

  Future<void> save(String id, Uint8List paint, Uint8List thumb) async {
    await _write(_paint(id), paint);
    await _write(_thumb(id), thumb);
  }

  Future<void> delete(String id) async {
    for (final f in [_paint(id), _thumb(id)]) {
      if (await f.exists()) await f.delete();
    }
  }

  static Future<Uint8List?> _read(File f) async =>
      await f.exists() ? await f.readAsBytes() : null;

  /// Written to one side then renamed, so a crash cannot leave half a file.
  static Future<void> _write(File f, Uint8List bytes) async {
    final temp = File('${f.path}.tmp');
    await temp.writeAsBytes(bytes, flush: true);
    await temp.rename(f.path);
  }
}
