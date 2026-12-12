import 'dart:io';
import 'dart:typed_data';

import 'package:colouring_app/paint/page_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late PageStore store;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('page_store');
    store = PageStore(folder);
  });

  tearDown(() async {
    try {
      await folder.delete(recursive: true);
    } on FileSystemException {
      // Windows may still hold a file open; it is only a temp folder.
    }
  });

  final full = Uint8List.fromList([1, 2, 3]);
  final thumb = Uint8List.fromList([4, 5]);

  test('kept pictures list newest first and come back intact', () async {
    expect(await store.listKept(), isEmpty);
    await store.keep('lion', full, thumb, at: DateTime(2026, 1, 1));
    await store.keep('fire_engine', full, thumb, at: DateTime(2026, 3, 1));
    await store.keep('lion', full, thumb, at: DateTime(2026, 2, 1));

    final kept = await store.listKept();
    expect(kept.map((k) => k.pageId), ['fire_engine', 'lion', 'lion']);
    expect(kept.first.time, DateTime(2026, 3, 1));
    expect(await kept.first.file.readAsBytes(), full);
    expect(await kept.first.thumb.readAsBytes(), thumb);
  });

  test('two keeps in the same moment are both kept', () async {
    final at = DateTime(2026, 5, 5);
    final a = await store.keep('cat', full, thumb, at: at);
    final b = await store.keep('cat', full, thumb, at: at);
    expect(a, isNot(b));
    expect(await store.listKept(), hasLength(2));
  });

  test('deleting removes the picture and its thumbnail, and leaves the colouring', () async {
    await store.save('lion', full, thumb);
    final k = await store.keep('lion', full, thumb);
    await store.deleteKept(k);
    expect(await store.listKept(), isEmpty);
    expect(k.file.existsSync(), isFalse);
    expect(k.thumb.existsSync(), isFalse);
    expect(await store.loadPaint('lion'), full);
  });
}
