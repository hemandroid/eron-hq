# Nimbus for iOS

The [SwiftUI app](NimbusDemo/NimbusDemoApp.swift) starts `EronApple` in its app initializer. Catalogue, Cart and Chaos record screen context. [Chaos](NimbusDemo/ChaosView.swift) adds breadcrumbs and demonstrates a handled error, a main-thread hang and three fatal paths. Screenshots are off.

## Run in Simulator

Use macOS, Git, Python 3, Xcode with an iOS 17+ simulator and Swift Package Manager. The app targets iOS 17 and Swift 5. The [SDK package](../../ios/Package.swift) requires Swift tools 5.9, supports iOS 15+ and resolves PLCrashReporter 1.12.0. The first build needs network access or a populated package cache.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/ios_nimbus
xcrun simctl list devices available
```

Boot one disposable iPhone in Simulator. If several are running, replace `booted` below with its UDID. Start the [local test listener](../../guide/README.md#local-test-listener) from `eron-hq` in another terminal. In `ios_nimbus`, use this fixture in a fresh checkout. Keep the literal `$()` so Xcode does not read `//` as a comment.

```sh
test -e Config.local.xcconfig || printf '%s\n' 'ERON_ENDPOINT = http:/$()/127.0.0.1:47831/ingest' 'ERON_APP_TOKEN = fake-token' > Config.local.xcconfig
xcodebuild -project NimbusDemo.xcodeproj -scheme NimbusDemo -configuration Release \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd \
  COMMIT_SHA="$(git rev-parse HEAD)" build
xcrun simctl install booted build/dd/Build/Products/Release-iphonesimulator/NimbusDemo.app
xcrun simctl launch booted dev.eron.demo.ios
```

Launch without the Xcode debugger so the crash reporter receives the signal. The simulator app is ad-hoc signed. Keep `NimbusDemo.app.dSYM` beside the app for the matching build. Check [engine compatibility](../../README.md#quick-start) before generating Apple symbol maps.

## Check capture

1. Select **Chaos → Report handled error**. Expect `apple / manual` with the app still open. [Inspect the listener](../../guide/README.md#check-a-report) and restart it before continuing.
2. Tap **Freeze checkout (hang)**. The default two-second watchdog detects the eight-second pause. Wait for recovery and check for `apple / hang`.
3. Trigger one crash at a time. **Pay with expired session** unwraps a missing session, **Sync inventory in background** raises a range exception on a worker thread, and **Load reviews (async)** indexes an empty array. Each ends the demo. Repeat the launch command without reinstalling. Expect one new `apple / appleCrash` per relaunch.

From this directory, `(cd ../../ios && swift test)` runs the SDK tests on macOS. It does not launch the simulator app.

## Add ERON to a SwiftUI app

Add the cloned `eron-hq/ios` directory as a **local** Swift package in Xcode and link the `EronApple` product to your new or existing target. The package manifest lives below the repository root. Copy the settings pattern in [Config.xcconfig](Config.xcconfig) and [Info.plist](NimbusDemo/Info.plist). Bind `EronEndpoint`, `EronAppToken` and `EronCommitSha` to `$(ERON_ENDPOINT)`, `$(ERON_APP_TOKEN)` and `$(COMMIT_SHA)`. Supply values in the target's build configuration. Use HTTPS outside Simulator. The demo permits local networking with `NSAllowsLocalNetworking`.

Use this entry point in a new project, or merge its initializer into the existing app. Keep one `@main` declaration.

```swift
import EronApple
import SwiftUI

@main
struct NimbusDemoApp: App {
    init() {
        let info = Bundle.main.infoDictionary ?? [:]
        func value(_ key: String) -> String { info[key] as? String ?? "" }
        do {
            try EronSDK.start(config: EronConfig(
                endpoint: value("EronEndpoint"), appToken: value("EronAppToken"),
                appVersion: value("CFBundleShortVersionString"), commitSha: value("EronCommitSha")))
        } catch {
            print("ERON start failed: \(type(of: error))")
        }
    }

    var body: some Scene {
        WindowGroup {
            Button("Report handled error") {
                EronSDK.report(NSError(domain: "Nimbus", code: 500))
            }
        }
    }
}
```

Confirm `manual` with the test button. See the [API](../../ios/Sources/EronApple/EronSDK.swift), [Apple integration guide](../../guide/getting-started-apple.md) and [Flutter host](../ios_flutter_hybrid/README.md).

## Troubleshooting

- **Check ERON config fails** when either setting is blank. Check the ignored file name, URL escaping and target configuration, then rebuild.
- **No crash after relaunch** can mean the debugger intercepted it. Use `simctl launch` for both runs and keep the installed app's data. For Keychain failures check signing and [Apple troubleshooting](../../guide/troubleshooting.md#apple-no-event-arrives).
