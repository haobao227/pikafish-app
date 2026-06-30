import 'package:flutter/foundation.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

class SettingsController extends ChangeNotifier {
  SettingsController(this._store);

  final LocalStore _store;
  AppSettings _settings = const AppSettings.defaults();

  AppSettings get settings => _settings;

  Future<void> load() async {
    _settings = _store.loadSettings();
    notifyListeners();
  }

  Future<void> save(AppSettings settings) async {
    await _store.saveSettings(settings);
    _settings = settings;
    notifyListeners();
  }

  String? loadLastPositionFen() {
    return _store.loadLastPositionFen();
  }

  Future<void> saveLastPositionFen(String fen) {
    return _store.saveLastPositionFen(fen);
  }
}
