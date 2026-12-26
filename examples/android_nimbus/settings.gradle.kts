pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositories { google(); mavenCentral() }
}
rootProject.name = "android_nimbus"
include(":app")
// The library's group is dev.eron, so dev.eron:eron-android resolves to this
// local build instead of a published artifact.
includeBuild("../../android")
