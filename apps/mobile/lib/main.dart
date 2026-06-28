import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/board/domain/fen_codec.dart';
import 'package:pikafish_mobile/features/game_record/application/game_record_controller.dart';
import 'package:pikafish_mobile/features/game_record/data/game_record_repository.dart';
import 'package:pikafish_mobile/features/settings/application/settings_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/pikafish_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final preferences = await SharedPreferences.getInstance();
  final settingsController = SettingsController(LocalStore(preferences));
  await settingsController.load();
  final recordRoot = await defaultGameRecordRootDirectory();
  final gameRecordController = GameRecordController(
    repository: GameRecordRepository(recordRoot),
    initialPosition: FenCodec.parse(pikafishStartingFen),
  );
  await gameRecordController.load();

  runApp(
    PikafishApp(
      settingsController: settingsController,
      gameRecordController: gameRecordController,
      enableStartupUpdateCheck: true,
      startupSplashDuration: const Duration(milliseconds: 900),
    ),
  );
}
