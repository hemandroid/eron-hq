plugins {
    id("com.android.library")
    id("org.jetbrains.kotlin.android")
}

apply(from = "../android-library.gradle")

android {
    namespace = "dev.eron.android.ndk"
}

// Shared with the Flutter plugin, which compiles EronNative.kt from source. It also sets
// minSdk 26, which Crashpad needs.
apply(from = "native-build.gradle")

dependencies {
    api(project(":eron-android"))
}
