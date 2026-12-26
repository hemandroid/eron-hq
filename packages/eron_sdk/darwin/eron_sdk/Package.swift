// swift-tools-version: 5.9
import Foundation
import PackageDescription

// Flutter links plugins through symlinks under ephemeral/Packages/.packages/, so resolve them
// before walking up to the repo's ios/ directory.
// This path dependency stays until the EronApple package is published.
let appleLayer = URL(fileURLWithPath: #filePath).resolvingSymlinksInPath()
    .deletingLastPathComponent()  // darwin/eron_sdk
    .appendingPathComponent("../../../../ios").standardizedFileURL.path

let package = Package(
    name: "eron_sdk",
    platforms: [
        .iOS("15.0"),
        .macOS("10.15"),
    ],
    products: [
        .library(name: "eron-sdk", targets: ["eron_sdk"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(name: "EronApple", path: appleLayer),
    ],
    targets: [
        .target(
            name: "eron_sdk",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "EronApple", package: "EronApple"),
            ]
        )
    ]
)
