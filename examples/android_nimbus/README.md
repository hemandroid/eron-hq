# Nimbus for Android

This Kotlin and Compose store shows how [NimbusApp](app/src/main/kotlin/dev/eron/demo/NimbusApp.kt) starts ERON before [MainActivity](app/src/main/kotlin/dev/eron/demo/MainActivity.kt). It records breadcrumbs, handled errors, uncaught JVM exceptions and main-thread freezes. Screenshots are off. For native C/C++ faults use the [optional NDK library](../../android/eron-android-ndk/README.md).

## Run on an emulator

Use Git, Python 3, JDK 21, Android SDK platform 35, platform-tools and one disposable Android Emulator (API 23+). Set `JAVA_HOME` and `ANDROID_HOME` to your JDK and SDK. Put `$ANDROID_HOME/platform-tools` on `PATH`. The [build](app/build.gradle.kts) targets Java 17 and API 35 with Gradle 8.14, AGP 8.7.3 and Kotlin 2.1.0. Use the wrapper so it can resolve the included SDK and Compose dependencies.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/android_nimbus
adb devices
```

Start the [local test listener](../../guide/README.md#local-test-listener) in a second terminal from `eron-hq`. Use only the fixture token. In the fresh checkout, run the following from `android_nimbus`. The shell guard preserves any existing configuration.

```sh
test -e local.properties || printf 'sdk.dir=%s\neron.endpoint=http://10.0.2.2:47831/ingest\neron.appToken=fake-token\n' "$ANDROID_HOME" > local.properties
./gradlew :app:assembleRelease
adb install -r app/build/outputs/apk/release/app-release.apk
adb shell am start -W dev.eron.demo/.MainActivity
```

[Shared build configuration](../eron-demo-config.gradle) requires both ERON properties, reads the Git commit and allows cleartext traffic for the HTTP fixture. The release APK uses R8 and a debug signing key. Keep `app/build/outputs/mapping/release/mapping.txt` for that build. For a physical device use a reachable HTTPS test endpoint and test token, then rebuild.

## Check capture

1. Add a product on **Catalogue**, visit **Cart**, then select **Chaos → Report handled error**. The app stays open. [Check the listener](../../guide/README.md#check-a-report) for one new `jvm / manual` row. Restart the listener before continuing.
2. In [Chaos](app/src/main/kotlin/dev/eron/demo/ui/ChaosScreen.kt), select **Freeze checkout (ANR)**. Wait eight seconds and choose **Wait** if prompted. Expect `jvm / anr`. The default threshold is five seconds.
3. Test **Pay with expired session** (main thread) and **Sync inventory in background** separately. Each terminates the demo. Choose **Close app** if Android shows a crash dialog, then repeat the `adb shell am start` command. Look for one new `jvm / jvmCrash` after each launch.

For the SDK's JVM tests run `(cd ../../android && ./gradlew :eron-android:testDebugUnitTest)`. They do not drive the store.

## Add ERON to your app

In a new or existing Kotlin app, add `includeBuild("../eron-hq/android")` to `settings.gradle.kts` when the two repositories are siblings. Add `implementation("dev.eron:eron-android")` inside the app's `dependencies`. The composite build supplies the version. Follow the [Android guide](../../guide/getting-started-android.md) to define the same BuildConfig fields and manifest cleartext placeholder. Verify `android.permission.INTERNET` in the merged manifest.

Use your app namespace and register `android:name=".NimbusApp"` on `<application>`, or merge the startup code into your existing Application.

```kotlin
import android.app.Application
import dev.eron.android.EronConfig
import dev.eron.android.EronSDK

class NimbusApp : Application() {
    override fun onCreate() {
        super.onCreate()
        EronSDK.init(this, EronConfig(
            endpoint = BuildConfig.ERON_ENDPOINT,
            appToken = BuildConfig.ERON_APP_TOKEN,
            appVersion = BuildConfig.VERSION_NAME,
            commitSha = BuildConfig.COMMIT_SHA,
        ))
    }
}
```

Use `EronSDK.report(IllegalStateException("Coupon service returned 500"))` in a test button and check for `manual` before testing crashes. The [SDK](../../android/eron-android/src/main/kotlin/dev/eron/android/EronSDK.kt) installs the uncaught exception handler. See [configuration](../../guide/configuration.md) for optional features and [the hybrid host](../android_flutter_hybrid/README.md) if you embed Flutter.

## Troubleshooting

- **SDK location not found** in the included build means the demo's `sdk.dir` alone is insufficient. Export `ANDROID_HOME` before running Gradle. For Java errors check [JDK 21](../../guide/troubleshooting.md#android-build-needs-jdk-21).
- **No second crash** can mean the first process still owns a system dialog. Close it and relaunch before checking delivery. The emulator uses `10.0.2.2` for the host. Its own `127.0.0.1` needs port reversal.
