import AgentClient
import Foundation
import MarketCore
import MarketTools

enum GuideChecks {
    static let all: [Check] = [
        Check(name: "Workspace guide sets chat behaviour: reply to what was asked, small talk stays small, tools first, files as fallback") {
            let guide = AgentWorkspace.guide
            for expected in ["chatting inside nativeView", "what was actually asked", "small talk", "what the user wants to look at", "Never start an analysis nobody asked for", "Do not read files or call tools unless", "fallback", "concise", "not investment advice"] {
                try expect(guide.contains(expected), "guide says \(expected)")
            }
            for tool in ToolName.allCases {
                try expect(guide.contains("`\(tool.rawValue)`"), "guide lists \(tool.rawValue)")
            }
            try expect(!AgentWorkspace.replaceableGuides.contains(guide), "the current guide is not an earlier template")
        },
        Check(name: "Every earlier shipped guide is replaced by the current one and any edited copy is left alone") {
            try expectEqual(AgentWorkspace.replaceableGuides.count, 3)
            try expectEqual(Set(AgentWorkspace.replaceableGuides).count, 3)
            let root = try temporaryDirectory()
            defer { try? FileManager.default.removeItem(at: root) }
            for (index, earlier) in AgentWorkspace.replaceableGuides.enumerated() {
                let pristine = AgentWorkspace(root: root.appendingPathComponent("pristine-\(index)"))
                try FileManager.default.createDirectory(at: pristine.root, withIntermediateDirectories: true)
                try Data(earlier.utf8).write(to: pristine.guideFile)
                try pristine.prepare()
                try expectEqual(try String(contentsOf: pristine.guideFile, encoding: .utf8), AgentWorkspace.guide)
                for (number, edit) in [earlier + "\nmy line\n", earlier + " ", String(earlier.dropLast()), "my own notes"].enumerated() {
                    let edited = AgentWorkspace(root: root.appendingPathComponent("edited-\(index)-\(number)"))
                    try FileManager.default.createDirectory(at: edited.root, withIntermediateDirectories: true)
                    try Data(edit.utf8).write(to: edited.guideFile)
                    try edited.prepare()
                    try expectEqual(try String(contentsOf: edited.guideFile, encoding: .utf8), edit)
                }
            }
            let current = AgentWorkspace(root: root.appendingPathComponent("current"))
            try current.prepare()
            try expectEqual(try String(contentsOf: current.guideFile, encoding: .utf8), AgentWorkspace.guide)
            try current.prepare()
            try expectEqual(try String(contentsOf: current.guideFile, encoding: .utf8), AgentWorkspace.guide)
        },
    ]
}
