# Nimbus chaos for Flutter

[This app](lib/main.dart) starts `eron_sdk` before `runApp` and demonstrates handled reports, framework and asynchronous errors, breadcrumbs and recovered UI stalls. Android and iOS add [native controls](lib/chaos/native_chaos.dart). The SDK also has macOS and Linux plugins. There is no web or Windows runner in this example.

## Start here

Use Git, Python 3 and Flutter 3.44.8 (Dart 3.12.2), the toolchain used for these checks. The [demo](pubspec.yaml) declares Dart `^3.5.0` but the checked-in [lockfile](pubspec.lock) resolves dependencies requiring Dart 3.11+ and Flutter 3.38.4+. Apple builds use Swift Package Manager with Flutter 3.44+. Run `flutter doctor -v` and install the tools for your chosen target below.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/flutter_nimbus
flutter pub get
flutter analyze
flutter test
```

Start the [test listener](../../guide/README.md#local-test-listener) from `eron-hq` in another terminal. Back in `flutter_nimbus`, define this shell helper for a **debug build only**. It uses the listener's fixture token and passes the build commit.

```sh
nimbus_build() {
  flutter build "$@" --dart-define=ERON_ENDPOINT=http://127.0.0.1:47831/ingest \
    --dart-define=ERON_APP_TOKEN=fake-token --dart-define=ERON_ALLOW_INSECURE=true \
    --dart-define=COMMIT_SHA="$(git rev-parse HEAD)"
}
```

Alternatively copy `dart_defines.example.json` to the ignored `dart_defines.local.json`, set the same four keys and run `flutter run --dart-define-from-file=dart_defines.local.json`. For a physical device or release use a reachable HTTPS test endpoint and its app token. Release mode ignores the HTTP opt-in. Keep Jira, AI and Slack credentials on the server.

### Android

Use JDK 21, SDK 36, platform-tools, NDK 28.2.13676358 and CMake 3.22.1. The [Gradle app](android/app/build.gradle.kts) compiles the C fault fixture even for the ordinary build. With Flutter 3.44.8 its default minimum is API 24. Boot one disposable emulator, set `ANDROID_HOME` and put `adb` on `PATH`. Check the [JDK Flutter uses](../../guide/troubleshooting.md#android-build-needs-jdk-21).

```sh
adb reverse tcp:47831 tcp:47831
nimbus_build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W dev.eron.flutter_nimbus/.MainActivity
```

Port reversal lets this debug app use loopback. For other hosts Android may block HTTP even when Dart allows it. Use HTTPS. Repeat the launch command after a crash. Remove this test forwarding rule afterwards with `adb reverse --remove tcp:47831`.

### iOS

Use macOS with Xcode and a booted iOS 15+ simulator. Check `xcrun simctl list devices available` and substitute the UDID for `booted` if needed.

```sh
nimbus_build ios --simulator --debug
xcrun simctl install booted build/ios/iphonesimulator/Runner.app
xcrun simctl launch booted dev.eron.flutterNimbus
```

Launch outside the debugger to let the crash handler run. Use the same launch command after a fatal test. See [AppDelegate.swift](ios/Runner/AppDelegate.swift) for the native triggers.

### macOS

Use macOS 12+ with Xcode. Both demo entitlements files grant outgoing network access. The [integration test](integration_test/desktop_capture_test.dart) starts its own loopback listener and checks one handled, async and framework report each. It asserts the macOS platform, so run it on this target only.

```sh
flutter test integration_test -d macos
nimbus_build macos --debug
open build/macos/Build/Products/Debug/flutter_nimbus.app
```

The demo has no signing team. Keychain error `-34018` can leave the **Dart** queue unencrypted. The [Apple SDK](../../ios/Sources/EronApple/EronSDK.swift) requires its own Keychain key and can fail to start separately. If startup stops before the controls respond, check for a Keychain prompt and inspect [key lookup](../../ios/Sources/EronApple/KeychainCipher.swift). A local debug build blocked there during a freeze check. Use synthetic data, a stable signing identity and Keychain Sharing for your own app. Verify the signed build separately.

### Linux

Use an x86-64 Linux desktop, GTK 3, a running Secret Service, clang, CMake, Ninja, pkg-config and the `libgtk-3-dev`, `libsecret-1-dev`, `libjsoncpp-dev` and `libcurl4-openssl-dev` development packages on Ubuntu.

```sh
nimbus_build linux --debug
build/linux/x64/debug/bundle/flutter_nimbus
```

If the desktop has no keyring service, the SDK can fall back to an unencrypted queue. Dart capture works without Crashpad. For native capture first [build Crashpad for Linux](../cpp_nimbus/README.md#build) in this clone. Then from `flutter_nimbus` run `ERON_CRASHPAD_OUT="$PWD/../../cpp/out/linux-x64" flutter build linux --release` and check for `build/linux/x64/release/bundle/crashpad_handler`. This command checks packaging only. Add HTTPS defines for a configured release.

## Test the controls

1. Tap **Report handled error**. Leave the app open for up to 60 seconds. [Check the listener](../../guide/README.md#check-a-report) for one `dart / manual` row. Restart it before the next test.
2. Tap **Async error** for `dart / platformDispatcher` (or `zone` in a guarded zone). **Framework error** opens a broken route and records `dart / flutterError`. Go back or reopen the app. **Freeze UI** blocks for about six seconds. After recovery look for `dart / uiStall`. On iOS the native hang detector can also observe a blocked main thread.
3. On mobile only, test **Crash main thread** and **Crash background thread** separately. Each ends the demo. Dismiss any system dialog and relaunch without reinstalling. Expect `jvm / jvmCrash` on Android or `apple / appleCrash` on iOS.
4. **Freeze main thread (ANR)** pauses for eight seconds. With this app's Dart watchdog active the [Android plugin](../../packages/eron_sdk/android/src/main/kotlin/dev/eron/flutter/EronSdkPlugin.kt) suppresses its JVM watchdog. Look for `dart / uiStall`. On iOS the same tap produced both `apple / hang` and `dart / uiStall` in Simulator. Check both before counting distinct freezes.

**Known iOS limitation.** The UI also shows **C crash via FFI (null pointer)** on iOS. It opens the Android-only `libnimbus_chaos.so` and reports a Dart `platformDispatcher` library-load error there. Use the Swift crash buttons for native iOS capture.

## Optional Android C crash

Use an ARM64 emulator or test device on API 26+. Install and initialize [depot_tools](../cpp_nimbus/README.md#build) on `PATH`. From `flutter_nimbus`, with the Android port reversal and listener active, rebuild with the [NDK add-on](../../android/eron-android-ndk/README.md).

```sh
export ANDROID_NDK="$ANDROID_HOME/ndk/28.2.13676358"
(cd ../.. && cpp/tool/build_crashpad.sh android-arm64)
nimbus_build apk --debug -P eronNative=true
adb install -r build/app/outputs/flutter-apk/app-debug.apk
adb shell am start -W dev.eron.flutter_nimbus/.MainActivity
```

Tap the C crash button only in this disposable build, wait for termination and relaunch. Look for a dump and `native / nativeCrash`. Without `eronNative=true` this control can kill the app without filing a native report.

## Add ERON to your app

The example uses `path: ../../packages/eron_sdk`. In a new or existing Flutter project merge this preview dependency into `pubspec.yaml`, then run `flutter pub get`.

```yaml
dependencies:
  eron_sdk:
    git:
      url: https://github.com/hemandroid/eron-hq.git
      path: packages/eron_sdk
```

Keep your existing root widget or try this test button first. The [SDK](../../packages/eron_sdk/lib/src/eron_sdk_base.dart) installs the Flutter and dispatcher hooks during initialization. Use the same debug defines or pass HTTPS settings.

```dart
import 'package:eron_sdk/eron_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void main() {
  EronSDK.init(
    endpoint: const String.fromEnvironment('ERON_ENDPOINT'),
    appToken: const String.fromEnvironment('ERON_APP_TOKEN'),
    allowInsecureEndpoint:
        kDebugMode && const bool.fromEnvironment('ERON_ALLOW_INSECURE'),
  );
  runApp(MaterialApp(home: Scaffold(body: Center(child: FilledButton(
    onPressed: () => EronSDK.report(
      StateError('Coupon service returned 500'), StackTrace.current,
    ),
    child: const Text('Report handled error'),
  )))));
}
```

Verify Android internet permission in the merged manifest and `com.apple.security.network.client` in both macOS entitlements. Do not install the native SDK a second time. See [Flutter integration](../../guide/getting-started-flutter.md), [API and options](../../packages/eron_sdk/README.md), [Android host](../android_flutter_hybrid/README.md) and [iOS host](../ios_flutter_hybrid/README.md).

## Troubleshooting

- **SDK not configured** means the demo received no endpoint. A configured endpoint with a blank token fails initialization. Rebuild with both defines.
- **Missing reports**. Check the listener before tapping, keep the app open for retries and verify port reversal with `adb reverse --list`. Do not clear app data between a crash and relaunch.
- **Missing native handler**. Verify the Crashpad target and opt-in setting for that exact build. Check [server troubleshooting](../../guide/troubleshooting.md) separately if the report arrives but a test ticket does not.
