import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../art/page_catalog.dart';
import 'letters.dart';

const String kWordsAsset = 'assets/words.json';

/// The words to trace after a picture's own word, from [kWordsAsset].
class WordBank {
  WordBank({this.sections = const {}, this.pictures = const {}});

  /// Shared by every picture in a section folder.
  final Map<String, List<String>> sections;

  /// For one picture, by file name.
  final Map<String, List<String>> pictures;

  /// A missing or broken file means just the picture's own word.
  static Future<WordBank> load() async {
    try {
      return WordBank.fromJson(await rootBundle.loadString(kWordsAsset));
    } catch (e) {
      debugPrint('Could not read $kWordsAsset: $e');
      return WordBank();
    }
  }

  factory WordBank.fromJson(String text) {
    final json = jsonDecode(text) as Map<String, dynamic>;
    Map<String, List<String>> lists(Object? value) => {
      for (final MapEntry(:key, :value) in ((value ?? {}) as Map<String, dynamic>).entries)
        key: [for (final w in value as List<dynamic>) w as String],
    };
    return WordBank(sections: lists(json['sections']), pictures: lists(json['pictures']));
  }

  /// Words per picture, its own included. More felt like it never ended.
  static const int kMaxWords = 5;

  /// The picture's own word first, then its own extra words in order, then
  /// its section's words shuffled, up to [kMaxWords]. Repeats and
  /// untraceable words are dropped.
  List<String> wordsFor(ArtPage page, {math.Random? random}) {
    final words = [page.word];
    final seen = {page.word.toLowerCase()};
    void add(String w) {
      final word = w.trim();
      if (words.length < kMaxWords && isTraceable(word) && seen.add(word.toLowerCase())) {
        words.add(word);
      }
    }

    pictures[page.id]?.forEach(add);
    final shared = [...?sections[page.section]]..shuffle(random ?? math.Random());
    shared.forEach(add);
    return words;
  }
}

/// Letters and spaces only, with at least one letter.
bool isTraceable(String word) =>
    word.split('').any(kLetters.containsKey) &&
    word.split('').every((c) => c == ' ' || kLetters.containsKey(c));
