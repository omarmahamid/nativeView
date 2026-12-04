import Foundation

public struct AgentWorkspace: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    public static func standard() -> AgentWorkspace {
        AgentWorkspace(root: AppDirectories.support().appendingPathComponent("agent-workspace", isDirectory: true))
    }

    public var chartsDirectory: URL { root.appendingPathComponent("charts", isDirectory: true) }
    public var marketFile: URL { root.appendingPathComponent("market.json") }
    public var guideFile: URL { root.appendingPathComponent("CLAUDE.md") }

    public func chartURL(fileName: String) -> URL {
        chartsDirectory.appendingPathComponent(fileName)
    }

    public func prepare() throws {
        try FileManager.default.createDirectory(at: chartsDirectory, withIntermediateDirectories: true)
        let existing = try? String(contentsOf: guideFile, encoding: .utf8)
        if existing == nil || existing.map(Self.replaceableGuides.contains) == true {
            try Data(Self.guide.utf8).write(to: guideFile, options: .atomic)
        }
    }

    public func writeChart(_ csv: String, fileName: String) throws {
        try prepare()
        let target = chartURL(fileName: fileName)
        try Data(csv.utf8).write(to: target, options: .atomic)
        let stale = (try? FileManager.default.contentsOfDirectory(at: chartsDirectory, includingPropertiesForKeys: nil)) ?? []
        for file in stale where file.pathExtension == "csv" && file.lastPathComponent != fileName {
            try? FileManager.default.removeItem(at: file)
        }
    }

    public func writeMarket(_ snapshot: MarketSnapshot) throws {
        try prepare()
        try snapshot.json().write(to: marketFile, options: .atomic)
    }
}
