import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_candidate.dart';
import 'package:pikafish_mobile/features/analysis/domain/analysis_state.dart';
import 'package:pikafish_mobile/features/analysis/presentation/opening_book_view.dart';
import 'package:pikafish_mobile/features/opening_book/data/cloud_opening_book_repository.dart';
import 'package:pikafish_mobile/features/opening_book/domain/opening_book_settings.dart';

void main() {
  testWidgets('reports selected candidate preview and toggles it off', (
    tester,
  ) async {
    final previews = <String?>[];
    final state = AnalysisState.initial().copyWithAnalysisData(
      enabled: true,
      connection: AnalysisConnectionState.analyzing,
      currentFen:
          'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
      lines: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults(),
            repository: _FakeCloudOpeningBookRepository([
              const OpeningBookCandidate(
                move: 'c3c4',
                rawScore: '1',
                scoreCp: 1,
                rank: 2,
                winrate: 50.08,
                note: '! (44-02)',
              ),
            ]),
            onPreviewMoveChanged: previews.add,
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('opening_book_candidate_c3c4')));
    await tester.pump();

    expect(previews, const ['c3c4']);
    expect(
      find.byKey(const ValueKey('opening_book_candidate_selected_c3c4')),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const ValueKey('opening_book_candidate_c3c4')));
    await tester.pump();

    expect(previews, const ['c3c4', null]);
    expect(
      find.byKey(const ValueKey('opening_book_candidate_selected_c3c4')),
      findsNothing,
    );
  });

  testWidgets(
    'filters placeholder candidates and keeps candidate list scrollable',
    (tester) async {
      final state = AnalysisState.initial().copyWithAnalysisData(
        enabled: true,
        connection: AnalysisConnectionState.analyzing,
        currentFen:
            'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
        lines: const [],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OpeningBookView(
              state: state,
              settings: const OpeningBookSettings.defaults(),
              repository: _FakeCloudOpeningBookRepository([
                for (var index = 0; index < 16; index += 1)
                  OpeningBookCandidate(
                    move: index.isEven ? 'c3c4' : 'g3g4',
                    rawScore: '$index',
                    scoreCp: index,
                    rank: index + 1,
                    winrate: 50 + index / 10,
                    note: '! (44-02)',
                  ),
                const OpeningBookCandidate(
                  move: 'e0e1',
                  rawScore: '??',
                  rank: 0,
                  note: '? (??-??)',
                ),
              ]),
              compact: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('opening_book_candidate_list')),
        findsOneWidget,
      );
      expect(find.byType(ListView), findsOneWidget);
      expect(find.textContaining('??'), findsNothing);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('opening_book_candidate_list')))
            .height,
        lessThanOrEqualTo(220),
      );
    },
  );

  testWidgets('shows endgame book recommendation as a visible candidate', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: _analysisState(),
            settings: const OpeningBookSettings.defaults(),
            repository: _FakeCloudOpeningBookRepository([
              const OpeningBookCandidate(
                move: 'c3c4',
                isEndgameRecommendation: true,
                endgameMetric: 'dtm',
              ),
            ]),
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('opening_book_candidate_c3c4')),
      findsOneWidget,
    );
    expect(find.textContaining('残局库推荐'), findsOneWidget);
    expect(find.textContaining('DTM'), findsOneWidget);
  });

  testWidgets(
    'stops regular cloud book at out-of-book ply while keeping endgame query',
    (tester) async {
      final repository = _RecordingCloudOpeningBookRepository();
      final state = _analysisState();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OpeningBookView(
              state: state,
              settings: const OpeningBookSettings.defaults(),
              repository: repository,
              currentPly: 4,
              compact: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.requests.single.includeKnownMoves, isTrue);
      expect(repository.requests.single.includeEndgameBook, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OpeningBookView(
              state: state,
              settings: const OpeningBookSettings.defaults(),
              repository: repository,
              currentPly: 5,
              compact: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.requests.last.includeKnownMoves, isFalse);
      expect(repository.requests.last.includeEndgameBook, isTrue);
      expect(find.text('已超过脱谱步数'), findsOneWidget);
      expect(find.textContaining('常规云库已停止查询'), findsOneWidget);
    },
  );

  testWidgets(
    'does not query when out-of-book limit disables regular book and endgame is off',
    (tester) async {
      final repository = _RecordingCloudOpeningBookRepository();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: OpeningBookView(
              state: _analysisState(),
              settings: const OpeningBookSettings.defaults().copyWith(
                outOfBookPlyLimit: 0,
                useEndgameBook: false,
              ),
              repository: repository,
              currentPly: 0,
              compact: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(repository.requests, isEmpty);
      expect(find.text('已超过脱谱步数'), findsOneWidget);
      expect(find.textContaining('常规云库已停止查询'), findsOneWidget);
    },
  );

  testWidgets('refreshes query when out-of-book limit changes', (tester) async {
    final repository = _RecordingCloudOpeningBookRepository();
    final state = _analysisState();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults(),
            repository: repository,
            currentPly: 5,
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requests.single.includeKnownMoves, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults().copyWith(
              outOfBookPlyLimit: 6,
            ),
            repository: repository,
            currentPly: 5,
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(repository.requests.length, 2);
    expect(repository.requests.last.includeKnownMoves, isTrue);
  });

  testWidgets('shows polished loading error and empty states', (tester) async {
    final state = _analysisState();
    final pendingRepository = _PendingCloudOpeningBookRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults(),
            repository: pendingRepository,
            compact: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(
      find.byKey(const ValueKey('opening_book_loading_state')),
      findsOneWidget,
    );
    expect(find.text('正在查询云库候选'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults(),
            repository: _FailingCloudOpeningBookRepository(),
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('opening_book_error_state')),
      findsOneWidget,
    );
    expect(find.text('云库查询失败'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('opening_book_retry_button')),
      findsOneWidget,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: OpeningBookView(
            state: state,
            settings: const OpeningBookSettings.defaults(),
            repository: _FakeCloudOpeningBookRepository([
              const OpeningBookCandidate(
                move: 'e0e1',
                rawScore: '??',
                rank: 0,
                note: '? (??-??)',
              ),
            ]),
            compact: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('opening_book_empty_state')),
      findsOneWidget,
    );
    expect(find.text('暂无有效开局库候选'), findsOneWidget);
  });
}

AnalysisState _analysisState() {
  return AnalysisState.initial().copyWithAnalysisData(
    enabled: true,
    connection: AnalysisConnectionState.analyzing,
    currentFen: 'rnbakabnr/9/1c5c1/p1p1p1p1p/9/9/P1P1P1P1P/1C5C1/9/RNBAKABNR w',
    lines: const [],
  );
}

class _FakeCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _FakeCloudOpeningBookRepository(this._candidates)
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  final List<OpeningBookCandidate> _candidates;

  @override
  Future<CloudBookQueryResult> queryAll(String fen) async {
    return CloudBookQueryResult.moves(_candidates);
  }

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    return CloudBookQueryResult.moves(_candidates);
  }
}

class _PendingCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _PendingCloudOpeningBookRepository()
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  @override
  Future<CloudBookQueryResult> queryAll(String fen) async {
    return Completer<CloudBookQueryResult>().future;
  }

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    return Completer<CloudBookQueryResult>().future;
  }
}

class _FailingCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _FailingCloudOpeningBookRepository()
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  @override
  Future<CloudBookQueryResult> queryAll(String fen) async {
    throw const CloudOpeningBookException('网络异常');
  }

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    throw const CloudOpeningBookException('网络异常');
  }
}

class _RecordingCloudOpeningBookRepository extends CloudOpeningBookRepository {
  _RecordingCloudOpeningBookRepository()
    : super(
        endpoint: Uri.parse('http://example.test/chessdb.php'),
        timeout: const Duration(seconds: 2),
      );

  final requests = <({bool includeKnownMoves, bool includeEndgameBook})>[];

  @override
  Future<CloudBookQueryResult> queryCandidates(
    String fen, {
    required bool includeKnownMoves,
    required bool includeEndgameBook,
  }) async {
    requests.add((
      includeKnownMoves: includeKnownMoves,
      includeEndgameBook: includeEndgameBook,
    ));
    return const CloudBookQueryResult.status(CloudBookResultKind.noBestMove);
  }
}
