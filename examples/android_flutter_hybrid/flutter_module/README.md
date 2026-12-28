# Flutter screen for the Android host

[The Android app](../README.md) owns the engine configuration and the native crash and freeze handlers. [This module](lib/main.dart) installs Dart error hooks and reports handled errors. It needs the host to pass exactly two strings in order, endpoint and token. Running `flutter run` by itself omits them and fails with `ArgumentError`.

## Build and test

Use Git, Python 3, Flutter 3.44.8 and Dart 3.12.2, plus JDK 21, Android SDK 36 and an API 24+ emulator. Start from a fresh clone. Skip cloning if you already have the host.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/android_flutter_hybrid/flutter_module
flutter pub get
flutter analyze
flutter build aar --no-profile
cd ..
```

From the parent directory, follow [the host instructions](../README.md#build-and-launch) for the [local listener](../../../guide/README.md#local-test-listener), ignored settings, install and launch. Resume after the host’s clone and device-listing block. Skip the module build you just ran. The Flutter activity supplies the fixture endpoint and `fake-token`. Use HTTPS in release builds. Keep provider keys off the client.

Select **Open Flutter screen**, tap **Report handled error** once and leave the app open for up to 60 seconds. [Inspect uploads](../../../guide/README.md#check-a-report) for `dart / manual`. The host README lists framework, async and freeze checks. A freeze should produce one `jvm / anr` from the native host.

## Reuse in another module

The [manifest](pubspec.yaml) uses `eron_sdk:` with `path: ../../../packages/eron_sdk`. Keep that layout or use the [Git dependency](../../../guide/getting-started-flutter.md#4-add-the-package-1-min). Keep the coordinates printed by `flutter build aar` in your [host dependencies](../app/build.gradle.kts), verify internet permission and pass the [entry point arguments](../app/src/main/kotlin/dev/eron/hybrid/HybridFlutterActivity.kt). In a new module use this minimal entry point. In an existing one keep your root widget.

```dart
import 'package:eron_sdk/eron_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

void main(List<String> args) {
  if (args.length != 2) throw ArgumentError('Expected endpoint and app token');
  EronSDK.init(
    endpoint: args[0],
    appToken: args[1],
    allowInsecureEndpoint: kDebugMode && args[0].startsWith('http://'),
    enableUiWatchdog: false,
  );
  runApp(MaterialApp(home: Scaffold(body: Center(child: FilledButton(
    onPressed: () => EronSDK.report(
      StateError('Coupon service returned 500'), StackTrace.current,
    ),
    child: const Text('Report handled error'),
  )))));
}
```

Disable the Dart watchdog only when the host monitors freezes. If changes do not appear, rebuild the AARs and reinstall the host. Do not add the standalone Android library alongside the plugin. See the [Dart API](../../../packages/eron_sdk/lib/eron_sdk.dart) and the [standalone Flutter example](../../flutter_nimbus/README.md).
