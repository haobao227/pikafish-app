import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';
import 'package:pikafish_mobile/features/analysis/application/analysis_controller.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';

void main() {
  group('AnalysisController', () {
    test(
      'starts disabled, enables a fen, updates multipv, and disables ready',
      () {
        final controller = AnalysisController();
        addTearDown(controller.dispose);

        expect(controller.state.enabled, isFalse);
        expect(
          controller.state.connection,
          AnalysisConnectionState.disconnected,
        );
        expect(controller.state.multipv, 3);
        expect(controller.state.currentFen, isNull);

        controller.enable(_fenA);

        expect(controller.state.enabled, isTrue);
        expect(controller.state.connection, AnalysisConnectionState.analyzing);
        expect(controller.state.currentFen, _fenA);

        controller.setMultipv(2);
        expect(controller.state.multipv, 2);

        controller.disable();

        expect(controller.state.enabled, isFalse);
        expect(controller.state.connection, AnalysisConnectionState.ready);
        expect(controller.state.currentFen, _fenA);
      },
    );

    test('rejects multipv values outside one through three', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      expect(() => controller.setMultipv(0), throwsRangeError);
      expect(() => controller.setMultipv(4), throwsRangeError);
    });

    test('notifies listeners when state changes', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() {
        notifications += 1;
      });

      controller.setMultipv(1);

      expect(notifications, 1);
    });

    test('maps analysis updates and exposes immutable lines', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(
        AnalysisUpdate(
          fen: _fenB,
          maxDepth: 18,
          elapsedMs: 1250,
          nodes: 32000,
          nps: 25600,
          lines: [
            AnalysisLineDto(
              multipv: 1,
              depth: 18,
              scoreCp: -42,
              pv: ['h2e2'],
              pvCn: ['炮二平五'],
              arrows: const [
                AnalysisArrowDto(
                  from: 'h2',
                  to: 'e2',
                  rank: 1,
                  color: '#d23f31',
                ),
              ],
              raw: 'info depth 18 multipv 1 score cp -42 pv h2e2',
            ),
          ],
        ),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenB);
      expect(controller.state.depth, 18);
      expect(controller.state.elapsedMs, 1250);
      expect(controller.state.nodes, 32000);
      expect(controller.state.nps, 25600);
      expect(controller.state.errorText, isNull);
      expect(controller.state.lines, hasLength(1));
      expect(() => controller.state.lines.clear(), throwsUnsupportedError);

      final line = controller.state.lines.single;
      expect(line.multipv, 1);
      expect(line.depth, 18);
      expect(line.scoreCp, -42);
      expect(line.mate, isNull);
      expect(line.pv, ['h2e2']);
      expect(line.pvCn, ['炮二平五']);
      expect(line.raw, contains('depth 18'));
      expect(() => line.pv.add('h9h8'), throwsUnsupportedError);
      expect(line.arrows.single.from, 'h2');
      expect(line.arrows.single.to, 'e2');
      expect(line.arrows.single.rank, 1);
      expect(line.arrows.single.color, '#d23f31');
    });

    test('maps active and inactive analysis state messages', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(
        AnalysisStateMessage(active: true, fen: _fenA, multipv: 2),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.currentFen, _fenA);
      expect(controller.state.multipv, 2);

      controller.handleServerMessage(
        AnalysisStateMessage(active: false, fen: _fenB, multipv: 3),
      );

      expect(controller.state.connection, AnalysisConnectionState.ready);
      expect(controller.state.currentFen, _fenB);
      expect(controller.state.multipv, 3);
    });

    test('stores analysis errors and clears them on the next update', () {
      final controller = AnalysisController();
      addTearDown(controller.dispose);

      controller.handleServerMessage(
        const AnalysisError(message: 'engine died'),
      );

      expect(controller.state.connection, AnalysisConnectionState.error);
      expect(controller.state.errorText, 'engine died');

      controller.handleServerMessage(
        AnalysisUpdate(
          fen: _fenA,
          maxDepth: 1,
          elapsedMs: 2,
          nodes: null,
          nps: null,
          lines: const [],
        ),
      );

      expect(controller.state.connection, AnalysisConnectionState.analyzing);
      expect(controller.state.errorText, isNull);
      expect(controller.state.nodes, isNull);
      expect(controller.state.nps, isNull);
    });
  });

  group('AnalysisState', () {
    test('copyWith can clear nullable fields', () {
      final state = AnalysisState.initial().copyWith(
        currentFen: _fenA,
        nps: 100,
        nodes: 200,
        errorText: 'stale',
      );

      final cleared = state.copyWith(
        currentFen: null,
        nps: null,
        nodes: null,
        errorText: null,
      );

      expect(cleared.currentFen, isNull);
      expect(cleared.nps, isNull);
      expect(cleared.nodes, isNull);
      expect(cleared.errorText, isNull);
    });
  });
}

const _fenA = '9/9/9/9/9/9/9/9/9/9 w';
const _fenB = '9/9/9/9/9/9/9/9/9/9 b';
