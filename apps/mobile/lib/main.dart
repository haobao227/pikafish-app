import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/pikafish_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final preferences = await SharedPreferences.getInstance();
  final settingsController = SettingsController(LocalStore(preferences));
  await settingsController.load();

  runApp(PikafishApp(settingsController: settingsController));
}
