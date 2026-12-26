plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

apply(from = "../../eron-demo-config.gradle")

android {
    namespace = "dev.eron.hybrid"
    compileSdk = 36
    defaultConfig {
        applicationId = "dev.eron.hybrid"
        minSdk = 24
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"
    }
    buildFeatures {
        compose = true
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

kotlin {
    compilerOptions { jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17 }
}

dependencies {
    // The AAR route, not a source include: with Flutter 3.44 and AGP 9 the pub plugins'
    // own Gradle scripts do not configure inside a host build. The module's plugin AAR
    // eron_sdk compiles the native eron-android sources itself, so EronSDK
    // arrives transitively from here. Adding dev.eron:eron-android as well would
    // put two copies of EronSDK (two crash handlers) into the APK.
    debugImplementation("dev.eron.flutter_module:flutter_debug:1.0")
    releaseImplementation("dev.eron.flutter_module:flutter_release:1.0")
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.9.3")
}
