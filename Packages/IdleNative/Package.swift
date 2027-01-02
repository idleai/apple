// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IdleNative",
    platforms: [.macOS(.v15)],
    products: [.library(name: "IdleNative", targets: ["IdleNative"])],
    targets: [
        .systemLibrary(name: "AppCoreBindingsFFI"),
        .target(name: "AppCoreBindings", dependencies: ["AppCoreBindingsFFI"]),
        .target(name: "Serde"),
        .target(
            name: "IdleNative",
            dependencies: ["AppCoreBindings", "Serde"],
            linkerSettings: [
                .linkedLibrary("idle_native"),
                .linkedFramework("Security"),
                .linkedFramework("SystemConfiguration"),
            ]),
        .testTarget(name: "IdleNativeTests", dependencies: ["IdleNative"]),
    ],
    swiftLanguageModes: [.v5]
)
