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

  Directory get _keptFolder => Directory('${folder.path}/kept');

  /// Keeps a finished copy: the whole picture with its outlines, and a thumbnail.
  Future<KeptPicture> keep(String pageId, Uint8List full, Uint8List thumb, {DateTime? at}) async {
    await _keptFolder.create(recursive: true);
    var millis = (at ?? DateTime.now()).millisecondsSinceEpoch;
    // Two keeps in the same millisecond must not overwrite each other.
    while (await File('${_keptFolder.path}/${pageId}_$millis.png').exists()) {
      millis++;
    }
    final kept = KeptPicture._(_keptFolder, pageId, millis);
    await _write(kept.thumb, thumb);
    await _write(kept.file, full);
    return kept;
  }

  /// Every kept picture, newest first.
  Future<List<KeptPicture>> listKept() async {
    if (!await _keptFolder.exists()) return [];
    final kept = <KeptPicture>[];
    await for (final f in _keptFolder.list()) {
      final k = KeptPicture._parse(_keptFolder, f.uri.pathSegments.last);
      if (k != null) kept.add(k);
    }
    kept.sort((a, b) => b.millis.compareTo(a.millis));
    return kept;
  }

  Future<void> deleteKept(KeptPicture kept) async {
    for (final f in [kept.file, kept.thumb]) {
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

/// A finished picture a child chose to keep. Everything about it is in its
/// file name, `<pageId>_<millis>.png`, so there is no index to fall out of step.
class KeptPicture {
  KeptPicture._(this._folder, this.pageId, this.millis);

  static final _name = RegExp(r'^(.+)_(\d+)\.png$');

  static KeptPicture? _parse(Directory folder, String fileName) {
    final m = _name.firstMatch(fileName);
    if (m == null) return null;
    return KeptPicture._(folder, m[1]!, int.parse(m[2]!));
  }

  final Directory _folder;
  final String pageId;
  final int millis;

  String get id => '${pageId}_$millis';
  DateTime get time => DateTime.fromMillisecondsSinceEpoch(millis);
  File get file => File('${_folder.path}/$id.png');
  File get thumb => File('${_folder.path}/$id.thumb.png');

  @override
  bool operator ==(Object other) => other is KeptPicture && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
