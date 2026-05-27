import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/core/protocol/messages.dart';

void main() {
  group('ServerMessage.fromJson', () {
    test('parses analysis updates with lines, Chinese moves, and arrows', () {
      final message = ServerMessage.fromJson({
        'type': 'analysis_update',
        'fen': '9/9/9/9/9/9/9/9/9/9 w',
        'maxDepth': 18,
        'elapsedMs': 1250,
        'nodes': 32000,
        'nps': 25600,
        'debug': {'lineCount': 1},
        'lines': [
          {
            'multipv': 1,
            'depth': 18,
            'scoreCp': -42,
            'pv': ['h2e2'],
            'pvCn': ['炮二平五'],
            'arrows': [
              {'from': 'h2', 'to': 'e2', 'rank': 1, 'color': '#d23f31'},
            ],
            'raw': 'info depth 18 multipv 1 score cp -42 pv h2e2',
          },
        ],
      });

      expect(message, isA<AnalysisUpdate>());
      final update = message as AnalysisUpdate;
      expect(update.fen, '9/9/9/9/9/9/9/9/9/9 w');
      expect(update.maxDepth, 18);
      expect(update.elapsedMs, 1250);
      expect(update.nodes, 32000);
      expect(update.nps, 25600);
      expect(update.debug?.lineCount, 1);
      expect(update.lines, hasLength(1));
      expect(
        () => update.lines.add(update.lines.first),
        throwsUnsupportedError,
      );

      final line = update.lines.single;
      expect(line.multipv, 1);
      expect(line.depth, 18);
      expect(line.scoreCp, -42);
      expect(line.mate, isNull);
      expect(line.pv, ['h2e2']);
      expect(line.pvCn, ['炮二平五']);
      expect(() => line.pvCn.add('兵七进一'), throwsUnsupportedError);
      expect(line.raw, contains('depth 18'));

      final arrow = line.arrows.single;
      expect(arrow.from, 'h2');
      expect(arrow.to, 'e2');
      expect(arrow.rank, 1);
      expect(arrow.color, '#d23f31');
    });

    test('parses analysis state with active and multipv', () {
      final message = ServerMessage.fromJson({
        'type': 'analysis_state',
        'active': true,
        'fen': '9/9/9/9/9/9/9/9/9/9 b',
        'multipv': 3,
      });

      expect(message, isA<AnalysisStateMessage>());
      final state = message as AnalysisStateMessage;
      expect(state.active, isTrue);
      expect(state.fen, '9/9/9/9/9/9/9/9/9/9 b');
      expect(state.multipv, 3);
    });

    test('parses analysis errors with diagnostic fields', () {
      final message = ServerMessage.fromJson({
        'type': 'analysis_error',
        'code': 'AUTH_REQUIRED',
        'message': 'access denied',
        'retryable': false,
        'details': {'closeCode': 1008},
      });

      expect(message, isA<AnalysisError>());
      final error = message as AnalysisError;
      expect(error.code, 'AUTH_REQUIRED');
      expect(error.message, 'access denied');
      expect(error.retryable, isFalse);
      expect(error.details, {'closeCode': 1008});
    });

    test('parses analysis queued messages', () {
      final message = ServerMessage.fromJson({
        'type': 'analysis_queued',
        'position': 2,
        'maxQueue': 20,
      });

      expect(message, isA<AnalysisQueued>());
      final queued = message as AnalysisQueued;
      expect(queued.position, 2);
      expect(queued.maxQueue, 20);
    });

    test('throws FormatException for unknown type', () {
      expect(
        () => ServerMessage.fromJson({'type': 'engine_ready'}),
        throwsFormatException,
      );
    });

    test('throws FormatException for missing required fields', () {
      expect(
        () => ServerMessage.fromJson({
          'type': 'analysis_update',
          'fen': '9/9/9/9/9/9/9/9/9/9 w',
          'elapsedMs': 1250,
          'lines': <Object?>[],
        }),
        throwsFormatException,
      );
    });

    test('throws FormatException for negative non-negative update fields', () {
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(maxDepth: -1)),
        throwsFormatException,
      );
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(elapsedMs: -1)),
        throwsFormatException,
      );
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(nodes: -1)),
        throwsFormatException,
      );
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(nps: -1)),
        throwsFormatException,
      );
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(lineDepth: -1)),
        throwsFormatException,
      );
      expect(
        () => ServerMessage.fromJson(_analysisUpdateJson(lineCount: -1)),
        throwsFormatException,
      );
    });
  });
}

Map<String, dynamic> _analysisUpdateJson({
  int maxDepth = 1,
  int elapsedMs = 1,
  int nodes = 1,
  int nps = 1,
  int lineDepth = 1,
  int lineCount = 1,
}) {
  return {
    'type': 'analysis_update',
    'fen': '9/9/9/9/9/9/9/9/9/9 w',
    'maxDepth': maxDepth,
    'elapsedMs': elapsedMs,
    'nodes': nodes,
    'nps': nps,
    'debug': {'lineCount': lineCount},
    'lines': [
      {
        'multipv': 1,
        'depth': lineDepth,
        'scoreCp': -12,
        'mate': -2,
        'pv': ['h2e2'],
        'pvCn': ['炮二平五'],
        'arrows': <Map<String, dynamic>>[],
        'raw': 'info depth $lineDepth pv h2e2',
      },
    ],
  };
}
