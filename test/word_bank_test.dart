import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:colouring_app/art/page_catalog.dart';
import 'package:colouring_app/trace/letters.dart';
import 'package:colouring_app/trace/word_bank.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final file = File(kWordsAsset).readAsStringSync();
  final bank = WordBank.fromJson(file);

  test('every word can be traced and fits on at most two lines', () {
    final all = [...bank.sections.values, ...bank.pictures.values].expand((w) => w);
    for (final w in all) {
      expect(isTraceable(w), isTrue, reason: w);
      expect(splitWord(w).length, lessThanOrEqualTo(2), reason: w);
      for (final line in splitWord(w)) {
        expect(wordWidth(line), lessThanOrEqualTo(kSplitWidth), reason: w);
      }
    }
  });

  test('every picture has words of its own, and sections match folders', () async {
    final pages = await loadCatalog();
    for (final p in pages) {
      expect(bank.pictures[p.id], isNotEmpty, reason: p.id);
    }
    final folders = pages.map((p) => p.section).whereType<String>().toSet();
    expect(bank.sections.keys.toSet(), folders);
    final ids = pages.map((p) => p.id).toSet();
    expect(ids.containsAll(bank.pictures.keys), isTrue,
        reason: 'words for a picture that does not exist: ${bank.pictures.keys.toSet().difference(ids)}');
  });

  test('own word first, then picture words in order, then section words, five at most', () {
    final lion = bank.wordsFor(ArtPage('assets/pages/zoo/lion.svg'), random: math.Random(1));
    expect(lion, ['Lion', 'Mane', 'Roar', 'Paw', 'Tail']);

    final b = WordBank(
      sections: {'zoo': ['Zoo', 'Keeper', 'Wild', 'Friend', 'Big']},
      pictures: {'yak': ['Horns']},
    );
    final yak = b.wordsFor(ArtPage('assets/pages/zoo/yak.svg'), random: math.Random(1));
    expect(yak.length, WordBank.kMaxWords);
    expect(yak.take(2), ['Yak', 'Horns']);
    expect(b.sections['zoo'], containsAll(yak.skip(2)));
  });

  test('repeats and untraceable words are dropped', () {
    final b = WordBank(
      sections: {'trains': ['Track', 'tram', 'Paw!', '123', '  ']},
      pictures: {'tram': ['Bell', 'Track', 'Tram']},
    );
    expect(b.wordsFor(ArtPage('assets/pages/trains/tram.svg'), random: math.Random(1)),
        ['Tram', 'Bell', 'Track']);
  });

  test('a picture with no words, or a broken file, keeps just its own word', () {
    expect(WordBank().wordsFor(ArtPage('assets/pages/elephant.png')), ['Elephant']);
    expect(() => WordBank.fromJson('{"sections": {"x": "nope"}}'), throwsA(anything));
    expect(jsonDecode(file), isA<Map<String, dynamic>>());
  });
}
