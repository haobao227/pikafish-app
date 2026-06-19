import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Android release packaging files', () {
    test('uses key.properties for release signing with debug fallback', () {
      final buildGradle = File(
        'android/app/build.gradle.kts',
      ).readAsStringSync();

      expect(buildGradle, contains('key.properties'));
      expect(buildGradle, contains('signingConfigs'));
      expect(buildGradle, contains('create("release")'));
      expect(buildGradle, contains('hasReleaseKeystore'));
      expect(buildGradle, contains('"release" else "debug"'));
      expect(buildGradle, isNot(contains('TODO: Add your own signing config')));
    });

    test('documents local release signing secrets without committing them', () {
      final example = File('android/key.properties.example').readAsStringSync();
      final gitignore = File('android/.gitignore').readAsStringSync();

      expect(example, contains('storePassword='));
      expect(example, contains('keyPassword='));
      expect(example, contains('keyAlias='));
      expect(example, contains('storeFile='));
      expect(gitignore, contains('key.properties'));
      expect(gitignore, contains('**/*.jks'));
    });

    test('declares network access for release builds', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(
        manifest,
        contains(
          '<uses-permission android:name="android.permission.INTERNET" />',
        ),
      );
      expect(manifest, contains('android:usesCleartextTraffic="true"'));
      expect(manifest, contains('android:label="Pikafish"'));
    });

    test('locks the MVP mobile app to portrait orientation', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();
      final mainDart = File('lib/main.dart').readAsStringSync();

      expect(manifest, contains('android:screenOrientation="portrait"'));
      expect(mainDart, contains('SystemChrome.setPreferredOrientations'));
      expect(mainDart, contains('DeviceOrientation.portraitUp'));
      expect(mainDart, isNot(contains('DeviceOrientation.landscape')));
    });

    test('uses placeholder launcher and splash assets', () {
      final launchBackground = File(
        'android/app/src/main/res/drawable/launch_background.xml',
      ).readAsStringSync();
      final launchBackgroundV21 = File(
        'android/app/src/main/res/drawable-v21/launch_background.xml',
      ).readAsStringSync();

      for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        expect(
          File(
            'android/app/src/main/res/mipmap-$density/ic_launcher.png',
          ).existsSync(),
          isTrue,
        );
      }
      expect(
        File('android/app/src/main/res/drawable/launch_logo.png').existsSync(),
        isTrue,
      );
      expect(launchBackground, contains('@drawable/launch_logo'));
      expect(launchBackgroundV21, contains('@drawable/launch_logo'));
    });

    test('documents release build and install commands', () {
      final docs = File(
        '../../docs/deployment/Android正式包打包发布说明.md',
      ).readAsStringSync();

      expect(docs, contains('flutter build apk --release'));
      expect(docs, contains('flutter build appbundle --release'));
      expect(docs, contains('keytool -genkeypair'));
      expect(docs, contains('android/key.properties'));
      expect(docs, contains('android:usesCleartextTraffic'));
    });
  });
}
