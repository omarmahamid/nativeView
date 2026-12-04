import AgentClient
import Foundation
import SwiftUI

enum AgentSnapshotFixtures {
    static let model = #"{"id":"model","name":"Model","category":"model","type":"select","currentValue":"opus","options":[{"value":"default","name":"Default"},{"value":"opus","name":"Opus"},{"value":"fable","name":"Fable"}]}"#
    static let effort = #"{"id":"effort","name":"Effort","category":"thought_level","type":"select","currentValue":"high","options":[{"value":"low","name":"Low"},{"value":"medium","name":"Medium"},{"value":"high","name":"High"},{"value":"max","name":"Max"}]}"#
    static let mode = #"{"id":"mode","name":"Mode","category":"mode","type":"select","currentValue":"default","options":[{"value":"default","name":"Default"},{"value":"acceptEdits","name":"Accept Edits"},{"value":"plan","name":"Plan"},{"value":"bypassPermissions","name":"Bypass"}]}"#
    static let fast = #"{"id":"fast_mode","name":"Fast mode","type":"boolean","currentValue":false}"#
    static let commands = #"{"sessionUpdate":"available_commands_update","availableCommands":[{"name":"compact","description":"Summarize the conversation","input":{"hint":"what to keep"}},{"name":"context","description":"Show what fills the context window"},{"name":"review","description":"Review recent changes"},{"name":"cost","description":"Show token usage"}]}"#
    static let usage = #"{"sessionUpdate":"usage_update","used":48200,"size":200000,"cost":{"amount":0.31,"currency":"USD"}}"#

    static func decode<Value: Decodable>(_ text: String, as type: Value.Type = Value.self) -> Value? {
        try? JSONDecoder().decode(Value.self, from: Data(text.utf8))
    }

    static func update(_ text: String) -> SessionUpdate? {
        decode(text)
    }

    static func facts(controls: Bool) -> SessionFacts {
        var facts = SessionFacts()
        guard controls else { return facts }
        let setup = decode("{\"configOptions\":[\(model),\(effort),\(fast),\(mode)]}", as: SessionSetup.self)
        facts.apply(.setup(setup ?? .empty))
        for text in [commands, usage] {
            if let update = update(text) { facts.apply(.update(update)) }
        }
        return facts
    }

    static func transcript(_ build: (inout Transcript) -> Void) -> [TranscriptItem] {
        var transcript = Transcript()
        build(&transcript)
        return transcript.items
    }

    static func apply(_ texts: [String], to transcript: inout Transcript) {
        for text in texts {
            if let update = update(text) { transcript.apply(update) }
        }
    }

    static func chunk(_ text: String) -> SessionUpdate {
        .agentMessage(.text(text))
    }

    static func statusLine(_ facts: SessionFacts, attach: Bool = false) -> StatusLineModel {
        StatusLineModel(
            menus: [facts.model, facts.effort, facts.mode].compactMap { $0 },
            more: facts.more,
            usage: facts.usage?.label,
            chartLabel: "AAPL · 5m · 156 bars",
            attachChart: attach,
            canAnalyze: true
        )
    }

    static func header(title: String, status: String, tint: Color, sessions: Bool) -> HeaderModel {
        HeaderModel(
            title: title,
            status: status,
            tint: tint,
            sessions: sessions ? [SessionSummary(sessionId: "a", cwd: "/w", title: "Review AAPL")] : nil,
            currentSessionID: nil,
            canNew: true,
            canStop: status == "Working",
            canOpen: true
        )
    }
}
