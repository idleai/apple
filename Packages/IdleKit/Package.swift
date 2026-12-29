// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "IdleKit",
    platforms: [.macOS(.v15)],
    products: [.library(name: "IdleKit", targets: ["IdleKit"])],
    dependencies: [
        .package(path: "../IdleNative"),
        .package(url: "https://github.com/jpsim/Yams.git", exact: "6.4.1"),
    ],
    targets: [
        .target(name: "IdleKit", dependencies: ["IdleNative", "Yams"]),
        .testTarget(name: "IdleKitTests", dependencies: ["IdleKit"]),
    ],
    swiftLanguageModes: [.v5]
)
