import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/board/domain/board_theme.dart';
import 'package:pikafish_mobile/features/engine_play/domain/engine_play_settings.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_settings.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  group('AppSettings', () {
    test('exposes installed board themes in menu order', () {
      expect(availableBoardThemes.map((theme) => theme.menuLabel), [
        '01_wood2',
        '02_default',
        '03_chess',
        '04_trial',
        '05_wood',
      ]);
    });

    test('uses MVP defaults', () {
      const settings = AppSettings.defaults();

      expect(settings.serverUrl, 'ws://10.0.2.2:8787');
      expect(settings.accessKey, isEmpty);
      expect(settings.multipv, 3);
      expect(settings.engineThreads, 4);
      expect(settings.engineHashMb, 64);
      expect(settings.analysisSource, AnalysisSource.online);
      expect(settings.localMoveTimeSeconds, 5);
      expect(settings.localMaxDepth, 16);
      expect(settings.localPonder, isFalse);
      expect(settings.boardThemeId, 'wood2');
      expect(settings.arrowColorValues, const [0xFF2E7D32, 0xFF1D4ED8]);
      expect(settings.soundEffectsEnabled, isFalse);
      expect(settings.restoreLastPositionOnStartup, isTrue);
      expect(settings.moveHintDisplayMode, MoveHintDisplayMode.always);
      expect(settings.hideScore, isFalse);
      expect(settings.hideThinkingDetails, isFalse);
      expect(settings.maxThinkingMoveCount, 8);
      expect(
        settings.enginePlaySettings.difficultyType,
        EngineDifficultyType.maxMoveTime,
      );
      expect(
        settings.enginePlaySettings.maxMoveTime,
        const Duration(seconds: 10),
      );
      expect(
        settings.enginePlaySettings.minimumMoveDelay,
        const Duration(seconds: 1),
      );
      expect(settings.openingBookSettings.useCloudEngineOpeningBook, isTrue);
      expect(settings.openingBookSettings.useCloudBook, isTrue);
      expect(
        settings.openingBookSettings.cloudBookUrl,
        'http://www.chessdb.cn/chessdb.php',
      );
      expect(settings.openingBookSettings.timeoutSeconds, 2);
      expect(settings.openingBookSettings.preferCloudBook, isFalse);
      expect(settings.openingBookSettings.useKnownMoves, isTrue);
      expect(settings.openingBookSettings.useEndgameBook, isTrue);
      expect(settings.openingBookSettings.useCandidateMoves, isFalse);
      expect(settings.openingBookSettings.outOfBookPlyLimit, 5);
    });

    test('round trips through json', () {
      const settings = AppSettings(
        serverUrl: 'ws://192.168.1.2:8787',
        accessKey: 'secret',
        multipv: 2,
        engineThreads: 4,
        engineHashMb: 256,
        analysisSource: AnalysisSource.local,
        localMoveTimeSeconds: 5,
        localMaxDepth: 20,
        localPonder: true,
        boardThemeId: 'default',
        arrowColorValues: [0xFF2E7D32, 0xFF1D4ED8],
        soundEffectsEnabled: true,
        restoreLastPositionOnStartup: false,
        moveHintDisplayMode: MoveHintDisplayMode.analysisOnly,
        hideScore: true,
        hideThinkingDetails: true,
        maxThinkingMoveCount: 16,
        enginePlaySettings: EnginePlaySettings(
          difficultyType: EngineDifficultyType.fixedMoveTimeOrDepth,
          maxMoveTime: Duration(seconds: 8),
          minimumMoveDelay: Duration(milliseconds: 1200),
          useOpeningMoveTime: true,
          openingMoveCount: 6,
          openingMoveTime: Duration(seconds: 12),
          useLateMoveTime: true,
          lateMoveAfterMinutes: 7,
          lateMoveTime: Duration(milliseconds: 700),
          backgroundThinking: false,
          backgroundThinkingAfterBookOnly: false,
          engineStartupWait: Duration(seconds: 25),
        ),
        openingBookSettings: OpeningBookSettings(
          useCloudEngineOpeningBook: false,
          useCloudBook: true,
          cloudBookUrl: 'https://example.test/chessdb.php',
          timeoutSeconds: 5,
          preferCloudBook: true,
          useKnownMoves: false,
          useEndgameBook: false,
          useCandidateMoves: true,
          outOfBookPlyLimit: 12,
        ),
      );

      final decoded = AppSettings.fromJson(settings.toJson());

      expect(decoded.serverUrl, settings.serverUrl);
      expect(decoded.accessKey, settings.accessKey);
      expect(decoded.multipv, settings.multipv);
      expect(decoded.engineThreads, settings.engineThreads);
      expect(decoded.engineHashMb, settings.engineHashMb);
      expect(decoded.analysisSource, settings.analysisSource);
      expect(decoded.localMoveTimeSeconds, settings.localMoveTimeSeconds);
      expect(decoded.localMaxDepth, settings.localMaxDepth);
      expect(decoded.localPonder, settings.localPonder);
      expect(decoded.boardThemeId, settings.boardThemeId);
      expect(decoded.arrowColorValues, settings.arrowColorValues);
      expect(decoded.soundEffectsEnabled, settings.soundEffectsEnabled);
      expect(
        decoded.restoreLastPositionOnStartup,
        settings.restoreLastPositionOnStartup,
      );
      expect(decoded.moveHintDisplayMode, settings.moveHintDisplayMode);
      expect(decoded.hideScore, settings.hideScore);
      expect(decoded.hideThinkingDetails, settings.hideThinkingDetails);
      expect(decoded.maxThinkingMoveCount, settings.maxThinkingMoveCount);
      expect(
        decoded.enginePlaySettings.toJson(),
        settings.enginePlaySettings.toJson(),
      );
      expect(
        decoded.openingBookSettings.toJson(),
        settings.openingBookSettings.toJson(),
      );
    });

    test('defaults missing json fields for compatibility', () {
      final empty = AppSettings.fromJson({});
      final partial = AppSettings.fromJson({'serverUrl': 'ws://server:8787'});

      expect(empty.serverUrl, 'ws://10.0.2.2:8787');
      expect(empty.accessKey, isEmpty);
      expect(empty.multipv, 3);
      expect(empty.engineThreads, 4);
      expect(empty.engineHashMb, 64);
      expect(empty.analysisSource, AnalysisSource.online);
      expect(empty.localMoveTimeSeconds, 5);
      expect(empty.localMaxDepth, 16);
      expect(empty.localPonder, isFalse);
      expect(empty.boardThemeId, 'wood2');
      expect(empty.arrowColorValues, const [0xFF2E7D32, 0xFF1D4ED8]);
      expect(empty.soundEffectsEnabled, isFalse);
      expect(empty.restoreLastPositionOnStartup, isTrue);
      expect(empty.moveHintDisplayMode, MoveHintDisplayMode.always);
      expect(empty.hideScore, isFalse);
      expect(empty.hideThinkingDetails, isFalse);
      expect(empty.maxThinkingMoveCount, 8);
      expect(empty.enginePlaySettings.maxMoveTime, const Duration(seconds: 10));
      expect(
        empty.openingBookSettings.cloudBookUrl,
        'http://www.chessdb.cn/chessdb.php',
      );
      expect(empty.openingBookSettings.timeoutSeconds, 2);
      expect(empty.openingBookSettings.outOfBookPlyLimit, 5);
      expect(partial.serverUrl, 'ws://server:8787');
      expect(partial.accessKey, isEmpty);
      expect(partial.multipv, 3);
      expect(partial.engineThreads, 4);
      expect(partial.engineHashMb, 64);
      expect(partial.analysisSource, AnalysisSource.online);
      expect(partial.localMoveTimeSeconds, 5);
      expect(partial.localMaxDepth, 16);
      expect(partial.localPonder, isFalse);
      expect(partial.boardThemeId, 'wood2');
      expect(partial.openingBookSettings.useCloudBook, isTrue);
    });

    test('production build migrates legacy debug server url to online url', () {
      expect(
        normalizeServerUrl(defaultDebugServerUrl, productBuild: true),
        defaultOnlineServerUrl,
      );
      expect(
        normalizeServerUrl('ws://custom.example/ws', productBuild: true),
        'ws://custom.example/ws',
      );
    });

    test(
      'accepts multipv one through six and move display count one through sixteen',
      () {
        for (final multipv in [1, 2, 3, 4, 5, 6]) {
          expect(AppSettings.fromJson({'multipv': multipv}).multipv, multipv);
        }
        for (final count in [1, 8, 16]) {
          expect(
            AppSettings.fromJson({
              'maxThinkingMoveCount': count,
            }).maxThinkingMoveCount,
            count,
          );
        }

        expect(
          () => AppSettings.fromJson({'multipv': 0}),
          throwsFormatException,
        );
        expect(
          () => AppSettings.fromJson({'multipv': 7}),
          throwsFormatException,
        );
        expect(
          () => AppSettings.fromJson({'maxThinkingMoveCount': 0}),
          throwsFormatException,
        );
        expect(
          () => AppSettings.fromJson({'maxThinkingMoveCount': 17}),
          throwsFormatException,
        );
      },
    );

    test(
      'accepts opening book out-of-book ply limits from zero through 200',
      () {
        for (final limit in [0, 5, 200]) {
          expect(
            AppSettings.fromJson({
              'openingBookSettings': {'outOfBookPlyLimit': limit},
            }).openingBookSettings.outOfBookPlyLimit,
            limit,
          );
        }

        expect(
          () => AppSettings.fromJson({
            'openingBookSettings': {'outOfBookPlyLimit': -1},
          }),
          throwsFormatException,
        );
        expect(
          () => AppSettings.fromJson({
            'openingBookSettings': {'outOfBookPlyLimit': 201},
          }),
          throwsFormatException,
        );
      },
    );

    test('migrates hidden or unknown board themes back to default theme', () {
      expect(
        AppSettings.fromJson({'boardThemeId': 'trial'}).boardThemeId,
        'trial',
      );
      expect(
        AppSettings.fromJson({'boardThemeId': 'wood'}).boardThemeId,
        'wood',
      );
      expect(
        AppSettings.fromJson({'boardThemeId': 'ink'}).boardThemeId,
        'wood2',
      );
    });

    test('accepts old three-arrow color settings by using the first two', () {
      final settings = AppSettings.fromJson({
        'serverUrl': 'ws://server:8787',
        'accessKey': 'key',
        'multipv': 3,
        'engineThreads': 1,
        'engineHashMb': 64,
        'arrowColorValues': [0xAAEF4444, 0xAA1D4ED8, 0xAAF59E0B],
      });

      expect(settings.arrowColorValues, const [0xFFEF4444, 0xFF1D4ED8]);
    });

    test('normalizes removed local engine options to current minimums', () {
      final settings = AppSettings.fromJson({
        'engineThreads': 1,
        'engineHashMb': 16,
        'localMoveTimeSeconds': 2,
        'localMaxDepth': 12,
      });

      expect(settings.engineThreads, 2);
      expect(settings.engineHashMb, 32);
      expect(settings.localMoveTimeSeconds, 5);
      expect(settings.localMaxDepth, 16);
    });
  });
}
