// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "EronApple",
    platforms: [.iOS(.v15), .macOS(.v10_15)],
    products: [
        .library(name: "EronApple", targets: ["EronApple"]),
    ],
    dependencies: [
        .package(url: "https://github.com/microsoft/plcrashreporter.git", exact: "1.12.0"),
    ],
    targets: [
        .target(
            name: "EronApple",
            dependencies: [.product(name: "CrashReporter", package: "plcrashreporter")],
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),
        // Crashes on purpose so the capture test can run it as a child process.
        .executableTarget(name: "EronCrashProbe", dependencies: ["EronApple"]),
        .testTarget(name: "EronAppleTests", dependencies: ["EronApple", "EronCrashProbe"]),
    ],
    swiftLanguageVersions: [.v5]
)
