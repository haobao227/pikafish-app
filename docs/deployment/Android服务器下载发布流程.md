# Android 服务器下载发布流程

本文档用于把 Android 正式 APK 发布到自己的服务器，并让 App 通过
`/api/app-release/latest?platform=android` 检查到新版本。真实环境只维护
`server/data/app-release/android-latest.json`，仓库里只提交示例文件
`server/data/app-release/android-latest.example.json`。

## 只更新 App 的最短流程

如果本次只修改了 Flutter App，不涉及 server、admin、nginx、线上引擎、线上棋谱数据，按下面流程发布即可：

1. 修改 App 版本号。

   在 `apps/mobile/pubspec.yaml` 中递增版本号，例如：

   ```yaml
   version: 0.1.1+2
   ```

   `0.1.1` 对应服务器更新清单里的 `versionName`，`2` 对应 `versionCode`。App 只会在服务器 `versionCode` 大于本地版本时提示更新。

2. 本地构建 release APK。

   ```powershell
   cd D:\js\pikafish_app\apps\mobile
   flutter build apk --release
   ```

   默认产物：

   ```text
   D:\js\pikafish_app\apps\mobile\build\app\outputs\flutter-apk\app-release.apk
   ```

   建议上传前按版本重命名，例如：

   ```text
   pikafish-0.1.1-2.apk
   ```

3. 上传 APK 到服务器下载目录。

   当前线上目录：

   ```text
   /root/pikafish_app/download/android/pikafish-0.1.1-2.apk
   ```

   对应公网下载地址：

   ```text
   http://121.37.117.12/downloads/android/pikafish-0.1.1-2.apk
   ```

4. 在服务器生成最新版本清单，并把更新说明写进 `--note`。

   ```bash
   cd /root/pikafish_app/server

   node dist/appRelease/createAndroidReleaseManifestCli.js \
     --apk /root/pikafish_app/download/android/pikafish-0.1.1-2.apk \
     --apk-url http://121.37.117.12/downloads/android/pikafish-0.1.1-2.apk \
     --version-name 0.1.1 \
     --version-code 2 \
     --note "优化线上引擎连接稳定性" \
     --note "修复若干界面显示问题" \
     --note "改进棋谱下载体验" \
     --output data/app-release/android-latest.json
   ```

   每一条 `--note` 都会显示在 App 的更新说明弹框里。只更新 App 时通常不需要重启 server，也不需要 reload nginx。

5. 验证 APK 和更新接口。

   ```bash
   curl -I http://121.37.117.12/downloads/android/pikafish-0.1.1-2.apk
   curl "http://121.37.117.12/api/app-release/latest?platform=android"
   ```

   然后用旧版本 App 启动，或在菜单中手动点击“检查更新”，确认能看到新版本说明和下载入口。

## 发布前检查

1. 确认本次版本号已经递增，例如 `apps/mobile/pubspec.yaml` 中为：

   ```yaml
   version: 0.2.1+13
   ```

   `0.2.1` 对应 manifest 的 `versionName`，`13` 对应 `versionCode`。App 只在
   线上 `versionCode` 大于本地版本时提示更新。

2. 确认正式签名文件已在本机配置好，且没有提交到仓库：

   ```text
   apps/mobile/android/key.properties
   apps/mobile/android/release/*.jks
   ```

3. 在发布机或本地工作区运行移动端基础检查：

   ```powershell
   cd D:\js\pikafish_app\apps\mobile
   flutter pub get
   flutter analyze
   flutter test
   ```

4. 确认服务器已有 Nginx 反代和静态目录规划：

   ```text
   /api/        -> http://127.0.0.1:8787
   /downloads/ -> /var/www/pikafish/downloads/
   ```

## 打正式包

在移动端目录打 release APK：

```powershell
cd D:\js\pikafish_app\apps\mobile
flutter build apk --release
```

默认输出文件：

```text
D:\js\pikafish_app\apps\mobile\build\app\outputs\flutter-apk\app-release.apk
```

建议按版本重命名后再上传：

```text
pikafish-0.2.1+13.apk
```

## 上传 APK

在服务器上创建静态下载目录：

```bash
sudo mkdir -p /var/www/pikafish/downloads/android
```

把 APK 上传到：

```text
/var/www/pikafish/downloads/android/pikafish-0.2.1+13.apk
```

确认 Nginx worker 可读。Debian/Ubuntu 常见用户是 `www-data`，CentOS 或部分
Nginx 镜像中可能是 `nginx`，请按实际服务用户替换：

```bash
sudo chown -R www-data:www-data /var/www/pikafish/downloads
sudo find /var/www/pikafish/downloads -type d -exec chmod 755 {} \;
sudo find /var/www/pikafish/downloads -type f -exec chmod 644 {} \;
```

上传后在服务器计算文件大小和 SHA256：

```bash
APK=/var/www/pikafish/downloads/android/pikafish-0.2.1+13.apk
stat -c%s "$APK"
sha256sum "$APK"
```

Windows 本地也可以在上传前计算一次，便于对照：

```powershell
$apk = "D:\js\pikafish_app\apps\mobile\build\app\outputs\flutter-apk\app-release.apk"
(Get-Item $apk).Length
(Get-FileHash $apk -Algorithm SHA256).Hash.ToLower()
```

## 生成 android-latest.json

推荐用服务端脚本生成 manifest，避免手写大小和 sha256。下面命令中的
`--note` 可以重复多次，每一条会进入 `releaseNotes`：

```bash
cd /opt/pikafish-app/server
npm run app-release:manifest:build -- \
  --apk /var/www/pikafish/downloads/android/pikafish-0.2.1+13.apk \
  --apk-url https://你的域名/downloads/android/pikafish-0.2.1+13.apk \
  --version-name 0.2.1 \
  --version-code 13 \
  --note "新增 Android 检查更新入口" \
  --note "支持通过服务器下载正式 APK" \
  --note "修复若干界面和稳定性问题" \
  --output data/app-release/android-latest.json
```

生成文件位置：

```text
/opt/pikafish-app/server/data/app-release/android-latest.json
```

如果需要手写，字段必须符合当前 app release manifest schema：

```json
{
  "platform": "android",
  "versionName": "0.2.1",
  "versionCode": 13,
  "apkUrl": "https://你的域名/downloads/android/pikafish-0.2.1+13.apk",
  "apkSizeBytes": 43123456,
  "sha256": "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
  "forceUpdate": false,
  "releaseNotes": [
    "新增 Android 检查更新入口",
    "支持通过服务器下载正式 APK",
    "修复若干界面和稳定性问题"
  ],
  "publishedAt": "2026-06-25T12:00:00.000+08:00"
}
```

## 线上验证

先验证 Nginx 配置并重载：

```bash
sudo nginx -t
sudo systemctl reload nginx
```

确认 APK 能被静态服务访问：

```bash
curl -I https://你的域名/downloads/android/pikafish-0.2.1+13.apk
```

期望状态码是 `200`，并能看到 `Cache-Control: public, max-age=3600`。

确认接口能返回最新 manifest：

```bash
curl -fsS "https://你的域名/api/app-release/latest?platform=android"
```

使用服务端验证脚本检查接口和 APK 下载地址。`--minimum-version-code` 建议填写上一版
App 的 `versionCode`，例如上一版是 `12`：

```bash
cd /opt/pikafish-app/server
npm run app-release:verify:build -- \
  --endpoint "https://你的域名/api/app-release/latest?platform=android" \
  --minimum-version-code 12
```

重点检查：

- `ok` 为 `true`。
- `release.versionCode` 是本次新版本。
- `release.apkUrl` 可以打开。
- `release.sha256` 是小写 64 位十六进制。
- `release.releaseNotes` 中文显示正常。

## App 验收

用低于本次 `versionCode` 的旧版 App 验收：

1. 启动 App，确认自动检查更新能弹出更新说明。
2. 在菜单中手动点击检查更新，确认也能弹出同一版本。
3. 点击下载更新，确认系统浏览器打开 APK 下载地址。
4. 下载完成后安装 APK。
5. 安装新版本后再次检查更新，确认不会重复提示同一版本。
6. 断网或服务器不可达时，确认 App 不崩溃，手动检查时显示友好错误。

## 回滚和注意事项

- 发现新版本严重问题时，优先把
  `/opt/pikafish-app/server/data/app-release/android-latest.json` 改回上一个稳定版本的
  `versionCode`、`apkUrl`、`apkSizeBytes` 和 `sha256`。
- 回滚不会让已经安装新 APK 的用户自动降级，只能阻止尚未升级的用户继续看到问题版本。
- 不要删除历史 APK，至少保留最近几个稳定版本，便于快速回滚。
- 不要提交真实的 `server/data/app-release/android-latest.json`、签名 keystore、
  `key.properties`、服务器 `.env` 或任何账号密码。
- `forceUpdate` 当前只作为 manifest 字段保留。启用前需要确认客户端已经实现强制升级拦截策略。
- APK 下载文件可以短缓存；最新版本信息应通过 `/api/app-release/latest` 获取，不要把真实
  `android-latest.json` 直接暴露为静态文件。
