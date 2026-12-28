# Android host with a Flutter screen

This [Compose host](app/src/main/kotlin/dev/eron/hybrid/MainActivity.kt) starts ERON in [HybridApp](app/src/main/kotlin/dev/eron/hybrid/HybridApp.kt). Its [Flutter module](flutter_module/README.md) captures Dart errors. The native host owns JVM crashes and the ANR watchdog on both screens. Start with this example if you are adding Flutter to an existing Android app.

## Build and launch

Use Git, Python 3, Flutter 3.44.8 with Dart 3.12.2, JDK 21, Android SDK platform 36, platform-tools and a disposable API 24+ emulator. The [app](app/build.gradle.kts) targets SDK 35 and Java 17. The wrapper uses Gradle 9.1.0 with AGP 9.0.1 and Kotlin 2.3.20. Set `JAVA_HOME` and `ANDROID_HOME` and put `adb` on `PATH`. Check `flutter doctor -v`. If Flutter selects another JDK, `flutter config --jdk-dir="$JAVA_HOME"` changes its setting for **all** projects.

```sh
git clone https://github.com/hemandroid/eron-hq.git
cd eron-hq/examples/android_flutter_hybrid
adb devices
```

Boot one emulator. Start the [test listener](../../guide/README.md#local-test-listener) at the clone root in a second terminal. In the host folder, create the ignored settings and build both AAR variants before Gradle resolves the host.

```sh
test -e local.properties || printf 'sdk.dir=%s\neron.endpoint=http://10.0.2.2:47831/ingest\neron.appToken=fake-token\n' "$ANDROID_HOME" > local.properties
(cd flutter_module && flutter pub get && flutter build aar --no-profile)
./gradlew :app:assembleDebug
adb install -r app/build/outputs/apk/debug/app-debug.apk
adb shell am start -W dev.eron.hybrid/.MainActivity
```

[The shared script](../eron-demo-config.gradle) reads both properties, records the Git commit and sets the manifest's cleartext flag. The host passes endpoint and token to Dart. Use HTTP only with the debug fixture. Rebuild with an HTTPS test endpoint and matching test token for a device or release.

## Exercise both layers

1. Tap **Open Flutter screen → Report handled error**. Opening the screen alone files nothing. Keep the app open for up to 60 seconds. [Check the listener](../../guide/README.md#check-a-report) for one `dart / manual`. Restart the listener between checks.
2. Try one action per row. Use Back to leave the broken Flutter route or return to the host. Let an eight-second freeze recover. After each fatal error dismiss the system crash dialog and repeat the launch command without reinstalling.

| Screen | Action | Expected runtime / source |
|---|---|---|
| Flutter | Dart async error | `dart / platformDispatcher` |
| Flutter | Dart framework error | `dart / flutterError` |
| Flutter | Freeze Dart (ANR) | `jvm / anr` |
| Host | Freeze main (ANR) | `jvm / anr` |
| Host | Kotlin crash (main) | `jvm / jvmCrash` on relaunch |
| Host | Kotlin crash (background) | `jvm / jvmCrash` on relaunch |

## Add the module to another host

1. In a new or existing Android app, adapt [settings.gradle.kts](settings.gradle.kts) to include `maven { url = uri("flutter_module/build/host/outputs/repo") }` and `maven { url = uri("https://storage.googleapis.com/download.flutter.io") }` alongside Google and Maven Central. Adjust the first path to the module. Add the generated artifacts in the app's `dependencies`.

   ```kotlin
   debugImplementation("dev.eron.flutter_module:flutter_debug:1.0")
   releaseImplementation("dev.eron.flutter_module:flutter_release:1.0")
   ```

2. Use the [Android guide](../../guide/getting-started-android.md) for BuildConfig and network settings. Skip its standalone library dependency. The plugin compiles the Android SDK and supplies it transitively. Place both classes in your app namespace so they resolve its generated `BuildConfig`, or import that class explicitly. Start the SDK once, in your own Application or this one.

```kotlin
import android.app.Application
import dev.eron.android.EronConfig
import dev.eron.android.EronSDK
import io.flutter.embedding.android.FlutterActivity

class HybridApp : Application() {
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

class HybridFlutterActivity : FlutterActivity() {
    override fun getDartEntrypointArgs(): List<String> =
        listOf(BuildConfig.ERON_ENDPOINT, BuildConfig.ERON_APP_TOKEN)
}
```

3. Register the Application and Flutter activity as in [AndroidManifest.xml](app/src/main/AndroidManifest.xml). Verify `android.permission.INTERNET` in the merged manifest. Launch the activity with `startActivity(Intent(this, HybridFlutterActivity::class.java))` from an Activity with `android.content.Intent` imported. Use the [module entry point](flutter_module/README.md) and repeat the handled test. The [plugin](../../packages/eron_sdk/android/src/main/kotlin/dev/eron/flutter/EronSdkPlugin.kt) checks whether the [native SDK](../../android/eron-android/src/main/kotlin/dev/eron/android/EronSDK.kt) already started.

## Troubleshooting

- **Missing or stale flutter_debug**. Rebuild the AARs after changing Dart, the plugin or the module package ID. Check the coordinates printed by Flutter. A source include can fail resolving `flutter.compileSdkVersion` with this toolchain.
- **Duplicate classes or handlers**. Remove a second direct `dev.eron:eron-android` dependency. Keep the host watchdog enabled and the Dart watchdog disabled.
- **No UI after a crash**. Check for **Close app** on the emulator before launching again. For JavaDoc failures verify [Flutter's JDK](../../guide/troubleshooting.md#android-build-needs-jdk-21).

Compare the [native Android app](../android_nimbus/README.md) and [iOS host](../ios_flutter_hybrid/README.md).
