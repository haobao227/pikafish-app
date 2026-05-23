import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/storage/local_store.dart';
import 'package:pikafish_mobile/features/positions/application/positions_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PositionsController', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('loads saved fens from local store', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      await store.savePositionFens(['fen a', 'fen b']);
      final controller = PositionsController(store);
      addTearDown(controller.dispose);

      await controller.load();

      expect(controller.positions.map((position) => position.fen), [
        'fen a',
        'fen b',
      ]);
    });

    test(
      'saves recent unique fens newest first with a maximum of 20',
      () async {
        final preferences = await SharedPreferences.getInstance();
        final store = LocalStore(preferences);
        final controller = PositionsController(store);
        addTearDown(controller.dispose);
        var notifications = 0;
        controller.addListener(() {
          notifications += 1;
        });

        for (var index = 0; index < 22; index += 1) {
          await controller.saveFen('fen $index');
        }
        await controller.saveFen('fen 10');

        final fens = controller.positions
            .map((position) => position.fen)
            .toList();
        expect(fens, hasLength(20));
        expect(fens.first, 'fen 10');
        expect(fens.where((fen) => fen == 'fen 10'), hasLength(1));
        expect(fens, isNot(contains('fen 0')));
        expect(fens, isNot(contains('fen 1')));
        expect(store.loadPositionFens(), fens);
        expect(notifications, 23);
      },
    );

    test('preserves stored fens when saving before an explicit load', () async {
      final preferences = await SharedPreferences.getInstance();
      final store = LocalStore(preferences);
      await store.savePositionFens([
        for (var index = 0; index < 20; index += 1) 'fen $index',
      ]);
      final controller = PositionsController(store);
      addTearDown(controller.dispose);

      await controller.saveFen('fen 10');
      await controller.saveFen('new');

      final fens = controller.positions
          .map((position) => position.fen)
          .toList();
      expect(fens, hasLength(20));
      expect(fens.take(3), ['new', 'fen 10', 'fen 0']);
      expect(fens.where((fen) => fen == 'fen 10'), hasLength(1));
      expect(fens, isNot(contains('fen 19')));
      expect(store.loadPositionFens(), fens);
    });
  });
}
