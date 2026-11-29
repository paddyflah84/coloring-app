import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AgeMode { little, big }

/// Grown-ups' choices, saved on the device.
class AppSettings extends ChangeNotifier {
  AppSettings(this._prefs);

  final SharedPreferences _prefs;

  AgeMode get mode =>
      _prefs.getString('mode') == 'big' ? AgeMode.big : AgeMode.little;

  /// Switching mode also puts the fill bucket back to that mode's default.
  set mode(AgeMode value) {
    _prefs.setString('mode', value.name);
    _prefs.remove('fill');
    notifyListeners();
  }

  bool get stayInside => mode == AgeMode.little;

  bool get fillBucket => _prefs.getBool('fill') ?? (mode == AgeMode.little);
  set fillBucket(bool value) => _set('fill', value);

  bool get sound => _prefs.getBool('sound') ?? true;
  set sound(bool value) => _set('sound', value);

  bool get speech => _prefs.getBool('speech') ?? true;
  set speech(bool value) => _set('speech', value);

  /// In letter units, where a capital is 100 tall.
  double get traceTolerance => mode == AgeMode.little ? 26 : 15;

  void _set(String key, bool value) {
    _prefs.setBool(key, value);
    notifyListeners();
  }
}
