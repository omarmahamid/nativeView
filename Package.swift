// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Tickwise",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "MarketCore", targets: ["MarketCore"]),
        .library(name: "AgentClient", targets: ["AgentClient"]),
        .library(name: "MarketTools", targets: ["MarketTools"]),
        .executable(name: "Tickwise", targets: ["Tickwise"]),
        .executable(name: "tickwise-mcp", targets: ["tickwise-mcp"]),
        .executable(name: "tickwise-check", targets: ["tickwise-check"]),
    ],
    targets: [
        .target(name: "MarketCore"),
        .target(name: "AgentClient"),
        .target(name: "MarketTools", dependencies: ["MarketCore"]),
        .executableTarget(name: "Tickwise", dependencies: ["MarketCore", "AgentClient", "MarketTools"]),
        .executableTarget(name: "tickwise-mcp", dependencies: ["MarketTools"]),
        .executableTarget(name: "tickwise-check", dependencies: ["MarketCore", "AgentClient", "MarketTools", "tickwise-mcp"]),
    ]
)
