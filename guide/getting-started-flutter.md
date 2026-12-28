# Getting started: Flutter

From nothing to a Jira ticket for a test crash in about 15 minutes. You need a Jira project, a Slack app with a bot token, and an API key for an AI model (or none: tickets then carry a prompt to analyse by hand).

To try capture without accounts, run [Flutter Nimbus](../examples/flutter_nimbus/README.md). For embedded screens use the [Android host](../examples/android_flutter_hybrid/README.md) or [iOS host](../examples/ios_flutter_hybrid/README.md).

## 1. Install the CLI (1 min)

The CLI is not on pub.dev yet, so install it from the GitHub repository:

```sh
dart pub global activate --source git https://github.com/hemandroid/eron-hq.git --git-path packages/eron_cli
```

## 2. Create your server (5 min)

```sh
eron create my_server --ui
```

It opens a setup page that checks each key against the real service ([the setup page](README.md#the-setup-page)).

At the Deploy step the page shows the `EronSDK.init(...)` snippet with your app token. Keep it for step 5.

## 3. Run the server locally (2 min)

```sh
cd my_server
eron engine fetch
eron run
```

`eron engine fetch` downloads the compiled server for this machine and checks it against the published checksums. `eron run` starts it with your project's settings. It listens on port `8787` on all network interfaces ([what that exposes](README.md#running-the-server-locally)). `GET /health` answers `ok`.

## 4. Add the package (1 min)

The package is not on pub.dev yet. Add it to your app's `pubspec.yaml` as a git dependency:

```yaml
dependencies:
  eron_sdk:
    git:
      url: https://github.com/hemandroid/eron-hq.git
      path: packages/eron_sdk
```

Then run `flutter pub get`. On iOS and macOS you need Flutter 3.44 or later, with Swift Package Manager support on (the default). See the [requirements](../README.md#requirements).

## 5. Start it (2 min)

Call `EronSDK.init` before `runApp`, with the endpoint and token from step 2 passed as `--dart-define` values (never committed). This is the core of the [Start snippet](../packages/eron_sdk/README.md#start):

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:eron_sdk/eron_sdk.dart';

const _endpoint = String.fromEnvironment('ERON_ENDPOINT');
const _appToken = String.fromEnvironment('ERON_APP_TOKEN');
// Cleartext stays an explicit, debug-only opt-in so a release build with an
// http:// endpoint fails loudly in the SDK instead of leaking the token.
const _allowInsecure =
    kDebugMode && bool.fromEnvironment('ERON_ALLOW_INSECURE');

void main() {
  EronSDK.init(
    endpoint: _endpoint,
    appToken: _appToken,
    allowInsecureEndpoint: _allowInsecure,
  );
  runApp(const MyApp());
}
```

From the app directory in another terminal, set `ERON_APP_TOKEN` to the test server’s app token. For a debug Android emulator use port reversal so the app can reach the server on loopback. On an iOS simulator or desktop skip the `adb` command.

```sh
adb reverse tcp:8787 tcp:8787
flutter run --dart-define=ERON_ENDPOINT=http://127.0.0.1:8787/ingest \
  --dart-define=ERON_APP_TOKEN="${ERON_APP_TOKEN:?Set the test app token}" \
  --dart-define=ERON_ALLOW_INSECURE=true
```

Dart’s HTTP opt-in does not override platform policy. Check Android internet permission and cleartext restrictions or use HTTPS. Remove the forwarding rule with `adb reverse --remove tcp:8787` when done. See [configuration.md](configuration.md).

## 6. Send a test crash (2 min)

```sh
eron test-crash --dir my_server
```

Run the CLI test from the directory containing `my_server`. It checks the server integrations. To test app capture, add a button with `onPressed: () => throw StateError('test crash')` in a disposable build. A Flutter callback error can upload while the app stays open. Keep it running for up to 60 seconds. Relaunch after a fatal native crash.

## 7. See the ticket and the alert (1 min)

A new Jira ticket holds the decoded trace, root cause and suggested fix, and Slack has the alert ([what to expect](README.md#the-ticket-and-the-alert)).

## 8. Release builds

A release trace is unreadable until it is decoded with the symbols of that exact build. In the app directory, set `ERON_ENDPOINT` to the full HTTPS ingest URL and `ERON_APP_TOKEN` to its app token. Build with the commit baked in, then bundle the symbols into the server.

```sh
flutter build apk --release --obfuscate --split-debug-info=build/symbols \
  --dart-define=COMMIT_SHA="$(git rev-parse HEAD)" \
  --dart-define=ERON_ENDPOINT="${ERON_ENDPOINT:?Set the HTTPS endpoint}" \
  --dart-define=ERON_APP_TOKEN="${ERON_APP_TOKEN:?Set the app token}"
eron bundle-symbols --app . --symbols build/symbols --server ../my_server
```

Redeploy the server after each release. See [Releasing an app](../packages/eron_cli/README.md#releasing-an-app).

Android C/C++ crash capture is opt-in and needs a local Crashpad build. Clone the repository, run `cpp/tool/build_crashpad.sh android-arm64` in it, and point the `eron_sdk` dependency at the clone with `path: <clone>/packages/eron_sdk`. Then build with `-P eronNative=true`. Native capture needs `minSdk` 26 and an `arm64-v8a` device. See [eron-android-ndk](../android/eron-android-ndk/README.md).
