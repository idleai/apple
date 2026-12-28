// swift-tools-version: 6.0

import Foundation
import PackageDescription

let dist = "Generated/Core/dist"
let link = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Generated/Link")
    .path
let package = Package(
    name: "IdleApple",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "Idle", targets: ["IdleMac"]),
        .library(name: "IdleKit", targets: ["IdleKit"]),
    ],
    dependencies: [
        .package(path: "\(dist)/types/swift/AppTypes"),
        .package(url: "https://github.com/jpsim/Yams.git", from: "6.0.0"),
    ],
    targets: [
        .systemLibrary(name: "AppCoreBindingsFFI", path: "\(dist)/native/swift"),
        .target(
            name: "AppCoreBindings", dependencies: ["AppCoreBindingsFFI"],
            path: "\(dist)/native/swift", exclude: ["boltffi.h", "module.modulemap"]),
        .target(
            name: "IdleKit", dependencies: ["AppCoreBindings", "AppTypes", "Yams"],
            linkerSettings: [.unsafeFlags(["-L", link]), .linkedFramework("Security")]),
        .executableTarget(name: "IdleMac", dependencies: ["IdleKit", "AppTypes"]),
        .testTarget(name: "IdleMacTests", dependencies: ["IdleKit", "IdleMac", "AppTypes"]),
    ],
    swiftLanguageModes: [.v5]
)
