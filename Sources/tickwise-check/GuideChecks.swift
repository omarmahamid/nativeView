import AgentClient
import CryptoKit
import Foundation
import MarketCore
import MarketTools

enum GuideChecks {
    static let all: [Check] = [
        Check(name: "Appearance setting reads light and dark, and falls back to System for a missing or unknown value") {
            try expectEqual(AppearanceMode(stored: "dark"), .dark)
            try expectEqual(AppearanceMode(stored: "light"), .light)
            try expectEqual(AppearanceMode(stored: nil), .system)
            try expectEqual(AppearanceMode(stored: "sepia"), .system)
            try expectEqual(AppearanceMode.allCases.map(\.title), ["System", "Light", "Dark"])
        },
        Check(name: "Workspace guide sets chat behaviour: reply to what was asked, small talk stays small, tools first, files as fallback") {
            let guide = AgentWorkspace.guide
            for expected in ["chatting inside Tickwise", "what was actually asked", "small talk", "what the user wants to look at", "Never start an analysis nobody asked for", "Do not read files or call tools unless", "fallback", "concise", "not investment advice"] {
                try expect(guide.contains(expected), "guide says \(expected)")
            }
            for tool in ToolName.allCases {
                try expect(guide.contains("`\(tool.rawValue)`"), "guide lists \(tool.rawValue)")
            }
            try expect(!AgentWorkspace.replaceableGuides.contains(guide), "the current guide is not an earlier template")
            try expect(!guide.lowercased().contains(LegacyNames.supportFolder.lowercased()), "the current guide never uses the old product name")
            try expect(guide.hasPrefix("# Tickwise chat"), "the current guide is headed with the product name")
        },
        Check(name: "Earlier shipped guides are byte-identical to what shipped, so an unedited file is always recognised") {
            let shipped: [(String, String, String)] = [
                ("phase one", AgentWorkspace.phaseOneGuide, "473411eb1f6fc90b805b2a58f6a358cf14b75893bbf1fddb9e6c9348cc0d4209"),
                ("phase two", AgentWorkspace.phaseTwoGuide, "a84b017a47ccdbf097ee66a7186874860052713a6c24f5c753eb01a54bb47388"),
                ("phase three", AgentWorkspace.phaseThreeGuide, "d02a5a86da9803b568cb997644aea3496b7b8f5550bfcaab61485bc6d27fb898"),
                ("phase four", AgentWorkspace.phaseFourGuide, "63f5a7035bd8c7478c404eb8821acbbd81f5f2c36a72c2fd98091cf00201cd77"),
            ]
            for (name, text, expected) in shipped {
                let digest = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
                try expectEqual(digest, expected)
                try expect(AgentWorkspace.replaceableGuides.contains(text), "\(name) is replaceable")
            }
            try expectEqual(AgentWorkspace.replaceableGuides, shipped.map(\.1))
        },
        Check(name: "Every earlier shipped guide is replaced by the current one and any edited copy is left alone") {
            try expectEqual(AgentWorkspace.replaceableGuides.count, 4)
            try expectEqual(Set(AgentWorkspace.replaceableGuides).count, 4)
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
