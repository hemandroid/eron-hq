# iOS host with a Flutter screen

This [SwiftUI host](Host/HostApp.swift) starts `EronApple` in the application delegate before running its Flutter engine. The [embedded module](flutter_module/README.md) captures Dart errors. Swift Package Manager resolves one native SDK for both. The host owns native crash and hang capture, including freezes on the embedded screen.

## Run in Simulator

Use macOS, Git, Python 3, Xcode with an iOS 17+ simulator, Flutter 3.44.8 with Dart 3.12.2, Swift Package Manager and Perl. The host uses Swift 5. The [native package](../../ios/Package.swift) requires Swift tools 5.9 and pins PLCrashReporter 1.12.0. Keep the full clone so package paths resolve. Boot one disposable iPhone in Simulator, or substitute the simulator UDID for `booted`.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/ios_flutter_hybrid
xcrun simctl list devices available
```

Start the [test listener](../../guide/README.md#local-test-listener) from `eron-hq` in a second terminal. In the host folder, use the fixture settings in a fresh checkout. Keep `$()` so Xcode does not treat `//` as a comment.

```sh
test -e Config.local.xcconfig || printf '%s\n' 'ERON_ENDPOINT = http:/$()/127.0.0.1:47831/ingest' 'ERON_APP_TOKEN = fake-token' > Config.local.xcconfig
./build_module.sh debug
xcodebuild -project Host.xcodeproj -scheme Host -configuration Debug \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd \
  COMMIT_SHA="$(git rev-parse HEAD)" build
xcrun simctl install booted build/dd/Build/Products/Debug-iphonesimulator/Host.app
xcrun simctl launch booted dev.eron.demo.hybrid
```

Use `simctl` without a debugger. The [wrapper](build_module.sh) resolves Dart packages, removes the generated module Podfile and repairs the copied plugin's local Swift dependency. Run it again when the module, plugin or checkout path changes. For a physical release build use `./build_module.sh release` with a matching Release host, device signing and a reachable HTTPS test server. Release Flutter needs a physical device for runtime testing.

## Test one event at a time

Tap **Open Flutter screen → Report handled error**. Alternatively launch the same action from the terminal with the following command. Use only one route per test.

```sh
xcrun simctl launch --terminate-running-process booted dev.eron.demo.hybrid -trigger dartHandled
```

Keep the app open for up to 60 seconds before the next launch. [Check the listener](../../guide/README.md#check-a-report) for one new `dart / manual` report. Restart the listener for further checks. Substitute another trigger below. Let freezes recover for eight seconds. When a crash ends the app, relaunch **without** `-trigger` to upload it.

| Screen and button | Test argument | Runtime / source |
|---|---|---|
| Host · Swift crash (main thread) | `swiftCrash` | `apple / appleCrash` after relaunch |
| Host · Swift crash (background thread) | `swiftBackground` | `apple / appleCrash` after relaunch |
| Host · Freeze the main thread | `hang` | `apple / hang` |
| Host · Open Flutter screen | none | No report |
| Flutter · Dart framework error | `dartFramework` | `dart / flutterError` |
| Flutter · Dart async error | `dartAsync` | `dart / platformDispatcher` |
| Flutter · Report handled error | `dartHandled` | `dart / manual` |
| Flutter · Freeze the UI | `dartFreeze` | `apple / hang` |

## Embed in a new or existing host

1. Add the [local Swift package](../../ios/Package.swift) and link the `EronApple` product. Follow the [Apple guide](../../guide/getting-started-apple.md) for build settings. Map the endpoint, token and commit into [Info.plist](Host/Info.plist). The demo permits local networking for the fixture. Keep remote traffic on HTTPS.
2. Build the [module](flutter_module/README.md). In Xcode add the local package `build/flutter/FlutterNativeIntegration/FlutterPluginRegistrant` and link its `FlutterPluginRegistrant` product as in [Host.xcodeproj](Host.xcodeproj/project.pbxproj). The wrapper finds the SDK two directories above the host, then under `ios/`. Adapt that path if you move the host. Use the same checkout of `ios/` for the plugin and the host. Keep the engine alive in the app delegate.
3. In an existing delegate, merge the launch method. For SwiftUI, attach the delegate with `@UIApplicationDelegateAdaptor(AppDelegate.self) var delegate` inside your App.

```swift
import SwiftUI
import Flutter
import FlutterPluginRegistrant
import EronApple

final class AppDelegate: NSObject, UIApplicationDelegate {
    let engine = FlutterEngine(name: "module")

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let info = Bundle.main.infoDictionary ?? [:]
        func value(_ key: String) -> String { info[key] as? String ?? "" }
        let endpoint = value("EronEndpoint"), token = value("EronAppToken")
        do {
            try EronSDK.start(config: EronConfig(
                endpoint: endpoint, appToken: token,
                appVersion: value("CFBundleShortVersionString"), commitSha: value("EronCommitSha")))
        } catch {
            print("ERON start failed: \(type(of: error))")
        }
        engine.run(withEntrypoint: nil, libraryURI: nil, initialRoute: nil,
                   entrypointArgs: [endpoint, token])
        GeneratedPluginRegistrant.register(with: engine)
        return true
    }
}
```

Present `FlutterViewController(engine: delegate.engine, nibName: nil, bundle: nil)` as in `FlutterScreen`. Keep `-trigger` out of real apps. Verify the handled test and one host crash in a disposable build. The [plugin](../../packages/eron_sdk/darwin/eron_sdk/Sources/eron_sdk/EronSdkPlugin.swift) checks [EronSDK.isStarted](../../ios/Sources/EronApple/EronSDK.swift) before installing a native handler.

## Troubleshooting

- **Missing Flutter packages or broken local path**. Build the module first. The plugin ships via Swift Package Manager and has no CocoaPods podspec. Rebuild after moving the checkout.
- **No event**. Confirm the ignored settings, URL escaping and launch mode. Check that the launch argument matches the table. Killing the process before the Dart upload can delay delivery.

Compare [native iOS](../ios_nimbus/README.md) and [Android add-to-app](../android_flutter_hybrid/README.md).
