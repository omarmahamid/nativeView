// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "nativeView",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MarketCore", targets: ["MarketCore"]),
        .executable(name: "nativeView", targets: ["nativeView"]),
        .executable(name: "nativeview-check", targets: ["nativeview-check"]),
    ],
    targets: [
        .target(name: "MarketCore"),
        .executableTarget(name: "nativeView", dependencies: ["MarketCore"]),
        .executableTarget(name: "nativeview-check", dependencies: ["MarketCore"]),
    ]
)
