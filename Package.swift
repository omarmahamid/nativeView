// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "nativeView",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MarketCore", targets: ["MarketCore"]),
        .library(name: "AgentClient", targets: ["AgentClient"]),
        .library(name: "MarketTools", targets: ["MarketTools"]),
        .executable(name: "nativeView", targets: ["nativeView"]),
        .executable(name: "nativeview-mcp", targets: ["nativeview-mcp"]),
        .executable(name: "nativeview-check", targets: ["nativeview-check"]),
    ],
    targets: [
        .target(name: "MarketCore"),
        .target(name: "AgentClient"),
        .target(name: "MarketTools", dependencies: ["MarketCore"]),
        .executableTarget(name: "nativeView", dependencies: ["MarketCore", "AgentClient", "MarketTools"]),
        .executableTarget(name: "nativeview-mcp", dependencies: ["MarketTools"]),
        .executableTarget(name: "nativeview-check", dependencies: ["MarketCore", "AgentClient", "MarketTools", "nativeview-mcp"]),
    ]
)
