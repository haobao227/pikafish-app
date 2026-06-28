import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_downloader.dart';
import 'package:pikafish_mobile/features/analysis/data/local_engine_asset_store.dart';
import 'package:pikafish_mobile/features/engine_play/presentation/engine_settings_screen.dart';
import 'package:pikafish_mobile/features/settings/domain/app_settings.dart';

void main() {
  testWidgets('does not duplicate registration settings in engine switch', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EngineSettingsScreen(initialSettings: AppSettings.defaults()),
      ),
    );

    expect(find.text('引擎切换'), findsOneWidget);
    expect(find.text('分析来源'), findsOneWidget);
    expect(find.text('线上引擎设置'), findsOneWidget);
    expect(find.text('联网注册'), findsNothing);
    expect(find.text('服务器地址'), findsNothing);
    expect(find.text('用户 Key'), findsNothing);
    expect(find.text('校验 Key'), findsNothing);
    expect(find.byKey(const ValueKey('engine_server_url')), findsNothing);
    expect(find.byKey(const ValueKey('engine_access_key')), findsNothing);
  });

  testWidgets('shows engine timing settings and placeholder difficulty types', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() async {
      await tester.binding.setSurfaceSize(null);
    });

    await tester.pumpWidget(
      const MaterialApp(
        home: EngineSettingsScreen(initialSettings: AppSettings.defaults()),
      ),
    );

    expect(find.text('\u5206\u6790\u6765\u6e90'), findsOneWidget);
    expect(find.text('\u7ebf\u4e0a\u5f15\u64ce\u8bbe\u7f6e'), findsOneWidget);
    expect(find.text('\u96be\u5ea6\u7c7b\u578b'), findsOneWidget);
    expect(
      find.text('\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4'),
      findsWidgets,
    );
    await tester.tap(find.byKey(const ValueKey('engine_difficulty_type')));
    await tester.pumpAndSettle();

    expect(find.text('\u56fa\u5b9a \u6b65\u65f6/\u6df1\u5ea6'), findsOneWidget);
    expect(find.text('\u5c40\u65f6(\u5360\u4f4d)'), findsOneWidget);
    expect(find.text('\u5206\u6570\u6b65\u65f6(\u5360\u4f4d)'), findsOneWidget);

    await tester.tap(
      find.text('\u6bcf\u6b65\u6700\u957f\u601d\u8003\u65f6\u95f4').last,
    );
    await tester.pumpAndSettle();

    expect(find.text('\u542f\u7528\u540e\u53f0\u601d\u8003'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(
        '\u4ec5\u5728\u5f00\u5c40\u5e93\u65e0\u62db\u6570\u540e\u624d\u4f7f\u7528\u540e\u53f0\u601d\u8003',
      ),
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.text(
        '\u4ec5\u5728\u5f00\u5c40\u5e93\u65e0\u62db\u6570\u540e\u624d\u4f7f\u7528\u540e\u53f0\u601d\u8003',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        '\u5f15\u64ce\u542f\u52a8\u65f6,\u6700\u957f\u7b49\u5f85\u65f6\u95f4',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows local engine asset controls after switching to local', (
    tester,
  ) async {
    final fixture = (await tester.runAsync(_AssetFixture.create))!;
    addTearDown(fixture.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: EngineSettingsScreen(
          initialSettings: const AppSettings.defaults(),
          assetStore: fixture.store,
          abiDirectoryProvider: () => fixture.abiDirectoryName,
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('\u672c\u5730\u5f15\u64ce'));
    await _pumpAssetWork(tester);

    expect(
      find.text('本地引擎资源（下载皮卡鱼开源软件为本地引擎）'),
      findsOneWidget,
    );
    expect(
      find.text('\u8d44\u6e90\u72b6\u6001\uff1a\u672a\u4e0b\u8f7d'),
      findsOneWidget,
    );
    expect(find.text('\u4e0b\u8f7d\u8d44\u6e90'), findsOneWidget);
    expect(find.text('\u5220\u9664\u672c\u5730\u8d44\u6e90'), findsOneWidget);
    expect(find.text('\u91cd\u65b0\u6821\u9a8c'), findsOneWidget);
  });

  testWidgets('download asset button refreshes ready status and version', (
    tester,
  ) async {
    final fixture = (await tester.runAsync(_AssetFixture.create))!;
    addTearDown(fixture.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: EngineSettingsScreen(
          initialSettings: const AppSettings.defaults().copyWith(
            analysisSource: AnalysisSource.local,
          ),
          assetStore: fixture.store,
          assetDownloaderFactory: (store) =>
              _FakeAssetDownloader(store as _FakeLocalEngineAssetStore),
          abiDirectoryProvider: () => fixture.abiDirectoryName,
        ),
      ),
    );
    await _pumpAssetWork(tester);

    expect(
      find.text('\u8d44\u6e90\u72b6\u6001\uff1a\u672a\u4e0b\u8f7d'),
      findsOneWidget,
    );

    await tester.tap(find.text('\u4e0b\u8f7d\u8d44\u6e90'));
    await _pumpAssetWork(tester);

    expect(
      find.text('\u8d44\u6e90\u72b6\u6001\uff1a\u5df2\u4e0b\u8f7d'),
      findsOneWidget,
    );
    expect(
      find.text('\u8d44\u6e90\u7248\u672c\uff1afake-engine-2026'),
      findsOneWidget,
    );
  });

  testWidgets('delete asset button confirms and removes local resource', (
    tester,
  ) async {
    final fixture = (await tester.runAsync(_AssetFixture.create))!;
    addTearDown(fixture.dispose);
    fixture.writeReadyResource(engineVersion: 'existing-version');

    await tester.pumpWidget(
      MaterialApp(
        home: EngineSettingsScreen(
          initialSettings: const AppSettings.defaults().copyWith(
            analysisSource: AnalysisSource.local,
          ),
          assetStore: fixture.store,
          abiDirectoryProvider: () => fixture.abiDirectoryName,
        ),
      ),
    );
    await _pumpAssetWork(tester);

    expect(
      find.text('\u8d44\u6e90\u72b6\u6001\uff1a\u5df2\u4e0b\u8f7d'),
      findsOneWidget,
    );
    expect(
      find.text('\u8d44\u6e90\u7248\u672c\uff1aexisting-version'),
      findsOneWidget,
    );

    await tester.tap(find.text('\u5220\u9664\u672c\u5730\u8d44\u6e90'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('\u5220\u9664'));
    await _pumpAssetWork(tester);

    expect(
      find.text('\u8d44\u6e90\u72b6\u6001\uff1a\u672a\u4e0b\u8f7d'),
      findsOneWidget,
    );
    expect(find.text('\u8d44\u6e90\u7248\u672c\uff1a--'), findsOneWidget);
  });
}

class _AssetFixture {
  _AssetFixture._(this.root, this.store);

  static const abiDirectory = 'android-arm64-v8a';

  final Directory root;
  final _FakeLocalEngineAssetStore store;

  String get abiDirectoryName => abiDirectory;

  static Future<_AssetFixture> create() async {
    final root = await Directory.systemTemp.createTemp(
      'pikafish-engine-settings-test-',
    );
    return _AssetFixture._(root, _FakeLocalEngineAssetStore());
  }

  void writeReadyResource({required String engineVersion}) {
    store.writeReadyResource(
      LocalEngineResourceMetadata(
        assetId: 'test-asset',
        engineVersion: engineVersion,
        sizeBytes: 3,
        sha256: 'abc123',
        downloadedAt: DateTime.parse('2026-06-18T12:30:00Z'),
      ),
    );
  }

  Future<void> dispose() => root.delete(recursive: true);
}

Future<void> _pumpAssetWork(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  });
  await tester.pump();
  await tester.pump();
}

class _FakeLocalEngineAssetStore extends LocalEngineAssetStore {
  _FakeLocalEngineAssetStore()
    : super(rootDirectoryProvider: () async => Directory.systemTemp);

  var _hasNnue = false;
  LocalEngineResourceMetadata? _metadata;

  void writeReadyResource(LocalEngineResourceMetadata metadata) {
    _hasNnue = true;
    _metadata = metadata;
  }

  @override
  Future<LocalEngineAssetState> readState({
    required String abiDirectory,
  }) async {
    if (!_hasNnue) {
      return const LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.missing,
        nnuePath: null,
        metadata: null,
      );
    }
    final metadata = _metadata;
    if (metadata == null) {
      return const LocalEngineAssetState(
        kind: LocalEngineAssetStateKind.metadataMissing,
        nnuePath: 'memory://pikafish.nnue',
        metadata: null,
      );
    }
    return LocalEngineAssetState(
      kind: LocalEngineAssetStateKind.ready,
      nnuePath: 'memory://pikafish.nnue',
      metadata: metadata,
    );
  }

  @override
  Future<void> saveResourceMetadata({
    required String abiDirectory,
    required LocalEngineResourceMetadata metadata,
  }) async {
    _hasNnue = true;
    _metadata = metadata;
  }

  @override
  Future<void> deleteLocalResource({required String abiDirectory}) async {
    _hasNnue = false;
    _metadata = null;
  }
}

class _FakeAssetDownloader extends LocalEngineAssetDownloader {
  _FakeAssetDownloader(this.store)
    : super(
        serverBaseUri: Uri.parse('http://localhost'),
        accessKey: '',
        store: store,
      );

  final _FakeLocalEngineAssetStore store;

  @override
  Future<LocalEngineResourceMetadata> downloadForAbi({
    required String abiDirectory,
    LocalEngineAssetDownloadProgress? onDownloadProgress,
  }) async {
    onDownloadProgress?.call(25);
    onDownloadProgress?.call(100);
    final metadata = LocalEngineResourceMetadata(
      assetId: 'fake-asset',
      engineVersion: 'fake-engine-2026',
      sizeBytes: 3,
      sha256: 'abc123',
      downloadedAt: DateTime.parse('2026-06-18T12:30:00Z'),
    );
    store.writeReadyResource(metadata);
    return metadata;
  }
}
