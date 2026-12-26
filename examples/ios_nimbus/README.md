# Nimbus (native iOS)

SwiftUI demo of `EronApple`. The Chaos tab has one button per event source: a Swift trap, an uncaught
`NSRangeException` on a background thread, a trap inside an async function, an 8 second main-thread hang and a
handled error.

## Run

1. `cp Config.local.xcconfig.example Config.local.xcconfig` and set `ERON_ENDPOINT` and `ERON_APP_TOKEN`
   (the file is git-ignored; the build fails without both). Keep the `$()` in the endpoint: it stops xcconfig
   reading `//` as a comment.
2. Build for the simulator, passing the commit the server should map traces to:

   ```sh
   xcodebuild -project NimbusDemo.xcodeproj -scheme NimbusDemo -configuration Release \
     -destination 'generic/platform=iOS Simulator' -derivedDataPath build/dd \
     COMMIT_SHA="$(git rev-parse HEAD)" build
   ```

3. Install and launch without a debugger (it would intercept the crash signals):
   `xcrun simctl install <udid> build/dd/Build/Products/Release-iphonesimulator/NimbusDemo.app`, then
   `xcrun simctl launch <udid> dev.eron.demo.ios`. Crashes are filed on the next launch.

The app is ad-hoc signed: an unsigned simulator app has no entitlements and Keychain calls fail. Plain `http` is
allowed for local listeners only (`NSAllowsLocalNetworking`); remote endpoints must be `https`. The Release build
writes `NimbusDemo.app.dSYM` next to the app for `eron bundle-symbols --dsym`.
