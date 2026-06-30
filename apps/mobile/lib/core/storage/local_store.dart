import 'dart:convert';

import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStore {
  const LocalStore(this._preferences);

  static const _settingsKey = 'settings';
  static const _positionsKey = 'positions';
  static const _lastPositionFenKey = 'lastPositionFen';

  final SharedPreferences _preferences;

  AppSettings loadSettings() {
    final encoded = _preferences.getString(_settingsKey);
    if (encoded == null) {
      return const AppSettings.defaults();
    }

    final decoded = jsonDecode(encoded);
    if (decoded is Map<String, dynamic>) {
      return AppSettings.fromJson(decoded);
    }
    throw const FormatException('Expected settings object');
  }

  Future<bool> saveSettings(AppSettings settings) {
    return _preferences.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  List<String> loadPositionFens() {
    return _preferences.getStringList(_positionsKey) ?? const [];
  }

  Future<bool> savePositionFens(List<String> fens) {
    return _preferences.setStringList(_positionsKey, fens);
  }

  String? loadLastPositionFen() {
    return _preferences.getString(_lastPositionFenKey);
  }

  Future<bool> saveLastPositionFen(String fen) {
    return _preferences.setString(_lastPositionFenKey, fen);
  }
}
