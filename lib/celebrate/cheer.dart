import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../app_settings.dart';

/// Sounds and speech. Failing to make a noise must never break the app, so
/// errors are only logged.
class Cheer {
  Cheer(this._settings);

  final AppSettings _settings;
  AudioPlayer? _player;
  FlutterTts? _tts;

  void letter(String character) {
    _play('letter.wav');
    _say(character.toLowerCase());
  }

  Future<void> word(String word) async {
    _play('word.wav');
    // Let the fanfare land before the voice comes in.
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await _say('Hooray! $word!');
  }

  /// A finished picture was kept.
  Future<void> saved() async {
    _play('word.wav');
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await _say('Saved! Well done!');
  }

  /// Reads a new word out, so children who cannot read yet know what it is.
  Future<void> say(String word) => _say(word);

  Future<void> _play(String file) async {
    if (!_settings.sound) return;
    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(AssetSource('sounds/$file'), volume: 0.8);
    } catch (e) {
      debugPrint('Sound failed: $e');
    }
  }

  Future<void> _say(String text) async {
    if (!_settings.speech) return;
    try {
      var tts = _tts;
      if (tts == null) {
        tts = _tts = FlutterTts();
        await tts.setSpeechRate(0.42);
        await tts.setPitch(1.15);
      }
      await tts.stop();
      await tts.speak(text);
    } catch (e) {
      debugPrint('Speech failed: $e');
    }
  }
}
