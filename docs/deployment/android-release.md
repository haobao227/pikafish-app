# Android Release 打包说明

这份说明用于把当前 Flutter Android MVP 打成可安装测试包。图标和启动页现在使用占位素材，后续替换 `android/app/src/main/res/` 里的图片即可。

## 1. 生成签名文件

在 `apps/mobile/` 目录执行：

```bash
mkdir -p android/release
keytool -genkeypair -v \
  -keystore android/release/pikafish-release.jks \
  -storetype JKS \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -alias pikafish-release
```

复制模板并填写真实密码：

```bash
cp android/key.properties.example android/key.properties
```

`android/key.properties` 和 `*.jks` 已在 `.gitignore` 中忽略，不要提交。

## 2. 构建 APK/AAB

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
flutter build appbundle --release
```

常用输出位置：

```text
build/app/outputs/flutter-apk/app-release.apk
build/app/outputs/bundle/release/app-release.aab
```

如果还没配置真实签名，release 会暂时回退到 debug keystore，方便本机验证流程；正式分发前必须配置 `android/key.properties`。

## 3. 安装到 Android 设备

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 4. 网络配置

当前 MVP 需要连接测试服务器，所以主 Manifest 已声明 Internet 权限。为了支持 `ws://服务器IP:8787` 的早期联调，暂时打开了：

```xml
android:usesCleartextTraffic="true"
```

正式上线如果切到 `wss://域名`，可以关闭明文流量。

## 5. 替换图标和启动页

当前占位文件：

```text
android/app/src/main/res/mipmap-*/ic_launcher.png
android/app/src/main/res/drawable/launch_logo.png
```

后续你提供正式素材后，保持文件名不变直接覆盖即可。
