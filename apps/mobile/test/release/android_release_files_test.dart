import 'dart:io';

import 'package:crypto/crypto.dart';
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
      expect(manifest, contains('android:label="@string/app_name"'));
      expect(
        File('android/app/src/main/res/values/strings.xml').readAsStringSync(),
        contains('<string name="app_name">\u5f08\u8c61</string>'),
      );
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

    test('uses project launcher and keeps native splash as plain white', () {
      final launchBackground = File(
        'android/app/src/main/res/drawable/launch_background.xml',
      ).readAsStringSync();
      final launchBackgroundV21 = File(
        'android/app/src/main/res/drawable-v21/launch_background.xml',
      ).readAsStringSync();
      final launchStylesV31 = File(
        'android/app/src/main/res/values-v31/styles.xml',
      ).readAsStringSync();
      final launchStylesNightV31 = File(
        'android/app/src/main/res/values-night-v31/styles.xml',
      ).readAsStringSync();
      final blankSplashIcon = File(
        'android/app/src/main/res/drawable/blank_splash_icon.xml',
      ).readAsStringSync();
      final iosLaunchScreen = File(
        'ios/Runner/Base.lproj/LaunchScreen.storyboard',
      ).readAsStringSync();
      final oldPlaceholderHashes = {
        'mdpi':
            'b32ef094b6c36d18ab77e3372efc10a42ff450629d055e932ffe172c825123a5',
        'hdpi':
            'e6b4adf89c428bb5ddb6583e3eb4aab279a6696e674548fa54da992c7ed2d766',
        'xhdpi':
            'f624ecebf821f6bb7f21a6731dc5d6dbf96573c55323d12ab7f4671a3db8db8d',
        'xxhdpi':
            'aacf3c94e1017ecd118711ae43b883759abb1e31b30255640362f00eb359263d',
        'xxxhdpi':
            '10ce1730e4e87659d7bfdf435bd01e61c2917c489d7199ff4ba634d5f472637f',
      };

      expect(File('assets/app_icon/app_icon.png').existsSync(), isTrue);

      for (final density in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi']) {
        final icon = File(
          'android/app/src/main/res/mipmap-$density/ic_launcher.png',
        );
        expect(icon.existsSync(), isTrue);
        expect(
          sha256.convert(icon.readAsBytesSync()).toString(),
          isNot(oldPlaceholderHashes[density]),
        );
      }
      expect(
        File('android/app/src/main/res/drawable/launch_logo.png').existsSync(),
        isTrue,
      );
      expect(launchBackground, isNot(contains('@drawable/launch_logo')));
      expect(launchBackgroundV21, isNot(contains('@drawable/launch_logo')));
      expect(
        launchStylesV31,
        contains('android:windowSplashScreenAnimatedIcon'),
      );
      expect(launchStylesV31, contains('@drawable/blank_splash_icon'));
      expect(launchStylesV31, isNot(contains('@drawable/launch_logo')));
      expect(launchStylesV31, isNot(contains('android:postSplashScreenTheme')));
      expect(
        launchStylesNightV31,
        contains('android:windowSplashScreenAnimatedIcon'),
      );
      expect(launchStylesNightV31, contains('@drawable/blank_splash_icon'));
      expect(
        launchStylesNightV31,
        isNot(contains('android:postSplashScreenTheme')),
      );
      expect(blankSplashIcon, contains('#00FFFFFF'));
      expect(iosLaunchScreen, isNot(contains('LaunchImage')));
      expect(iosLaunchScreen, isNot(contains('imageView')));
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

    test('provides a safe environment-driven one click deploy script', () {
      final script = File(
        '../../scripts/android-release/deploy_android_release.ps1',
      );

      expect(script.existsSync(), isTrue);

      final content = script.readAsStringSync();
      expect(content, contains('deploy_android_release.local.ps1'));
      expect(content, contains(r'& $localConfigPath'));
      expect(content, contains(r'$env:PIKAFISH_RELEASE_HOST'));
      expect(content, contains(r'$env:PIKAFISH_RELEASE_USER'));
      expect(content, contains(r'$env:PIKAFISH_RELEASE_SSH_KEY'));
      expect(content, contains(r'$env:PIKAFISH_RELEASE_PUBLIC_BASE_URL'));
      expect(content, contains(r'$env:PIKAFISH_RELEASE_NOTES'));
      expect(content, contains(r'[switch]$DryRun'));
      expect(content, contains('"--build-name"'));
      expect(content, contains(r'$versionName'));
      expect(content, contains('"--build-number"'));
      expect(content, contains(r'$versionCode.ToString()'));
      expect(content, contains('createAndroidReleaseManifestCli.js'));
      expect(content, contains('/api/app-release/latest?platform=android'));
      expect(content, contains('Test-AndroidReleaseEndpoint'));
      expect(content, contains('Invoke-WebRequest'));
      expect(content, isNot(contains('verifyAndroidReleaseCli.js')));
      expect(content, contains('mkdir -p'));
      expect(content, isNot(contains('Remove-Item')));
      expect(content, isNot(contains(' rm ')));
      expect(content, isNot(contains('scp://')));

      final gitignore = File('../../.gitignore').readAsStringSync();
      expect(
        gitignore,
        contains('scripts/android-release/deploy_android_release.local.ps1'),
      );
    });
  });
}
