import AgentClient
import Foundation

enum AgentFactsChecks {
    static func option(_ text: String) throws -> ConfigOption {
        try AgentWireChecks.decode(text)
    }

    static let modelJSON = #"{"id":"model","name":"Model","category":"model","type":"select","currentValue":"opus","options":[{"value":"opus","name":"Opus"},{"value":"fable","name":"Fable","description":"newest"}]}"#
    static let effortJSON = #"{"id":"effort","name":"Effort","category":"thought_level","type":"select","currentValue":"max","options":[{"value":"low","name":"Low"},{"value":"max","name":"Max"}]}"#
    static let modeJSON = #"{"id":"mode","name":"Mode","category":"mode","type":"select","currentValue":"default","options":[{"value":"default","name":"Default"},{"value":"plan","name":"Plan"}]}"#
    static let fastJSON = #"{"id":"fast_mode","name":"Fast mode","type":"boolean","currentValue":false}"#
    static let futureJSON = #"{"id":"widget","name":"Widget","type":"slider","currentValue":3}"#

    static func setup(_ options: [String], modes: ModeState? = nil) throws -> SessionSetup {
        SessionSetup(modes: modes, configOptions: try options.map(option))
    }

    static func build(_ options: [String], modes: ModeState? = nil) throws -> SessionFacts {
        var facts = SessionFacts()
        facts.apply(.setup(try setup(options, modes: modes)))
        return facts
    }

    static func updated(_ text: String) throws -> SessionFacts.Event {
        .update(try AgentWireChecks.update(text))
    }

    static let all: [Check] = [
        Check(name: "Config options decode flat and grouped selects, booleans, unknown kinds and categories, and drop malformed ones") {
            let model = try option(modelJSON)
            try expectEqual(model.category, ConfigCategory.model)
            guard case .select(let current, let choices) = model.kind else { throw CheckFailure(description: "select") }
            try expectEqual(current, "opus")
            try expectEqual(choices.map(\.name), ["Opus", "Fable"])
            try expectEqual(choices[1].description, "newest")
            let grouped = try option(#"{"id":"agent","name":"Agent","type":"select","currentValue":"a","options":[{"group":"g1","name":"Built-in","options":[{"value":"a","name":"A"}]},{"group":"g2","name":"Custom","options":[{"value":"b","name":"B"},{"nope":1}]}]}"#)
            guard case .select(_, let flattened) = grouped.kind else { throw CheckFailure(description: "grouped") }
            try expectEqual(flattened.map(\.value), ["a", "b"])
            try expectEqual(flattened.map(\.group), ["Built-in", "Custom"])
            try expectEqual(try option(fastJSON).kind, ConfigOptionKind.toggle(false))
            try expectEqual(try option(futureJSON).kind, ConfigOptionKind.unknown("slider"))
            try expectEqual(try option(#"{"id":"x","name":"X","category":"brand_new","type":"select","currentValue":"a","options":[]}"#).category, ConfigCategory.other)
            try expectEqual(try option(#"{"id":"x","name":"X","type":"select"}"#).kind, ConfigOptionKind.unknown("select"))
            let setup: SessionSetup = try AgentWireChecks.decode(#"{"modes":{"currentModeId":"plan","availableModes":[{"id":"plan","name":"Plan"},{"name":"no id"}]},"configOptions":[{"name":"no id"},\#(modelJSON),5]}"#)
            try expectEqual(setup.configOptions.map(\.id), ["model"])
            try expectEqual(setup.modes?.available.map(\.id), ["plan"])
            let empty: SessionSetup = try AgentWireChecks.decode("null")
            try expectEqual(empty, SessionSetup.empty)
            let created: NewSessionResult = try AgentWireChecks.decode(#"{"sessionId":"s1","configOptions":[\#(effortJSON)]}"#)
            try expectEqual(created.sessionId, "s1")
            try expectEqual(created.setup.configOptions.count, 1)
        },
        Check(name: "Capabilities advertise listing and resuming only when the agent says so") {
            let full: InitializeResult = try AgentWireChecks.decode(#"{"protocolVersion":1,"agentCapabilities":{"loadSession":true,"sessionCapabilities":{"list":{},"resume":{},"close":{}}}}"#)
            try expectEqual(full.agentCapabilities.listSessions, true)
            try expectEqual(full.agentCapabilities.resumeSession, true)
            try expectEqual(full.agentCapabilities.canReopenSessions, true)
            let nulls: InitializeResult = try AgentWireChecks.decode(#"{"protocolVersion":1,"agentCapabilities":{"loadSession":true,"sessionCapabilities":{"list":null}}}"#)
            try expectEqual(nulls.agentCapabilities.listSessions, false)
            try expectEqual(nulls.agentCapabilities.canReopenSessions, false)
            let listOnly: InitializeResult = try AgentWireChecks.decode(#"{"protocolVersion":1,"agentCapabilities":{"sessionCapabilities":{"list":{}}}}"#)
            try expectEqual(listOnly.agentCapabilities.canReopenSessions, false)
            let broken: InitializeResult = try AgentWireChecks.decode(#"{"protocolVersion":1,"agentCapabilities":{"sessionCapabilities":5}}"#)
            try expectEqual(broken.agentCapabilities.listSessions, false)
        },
        Check(name: "New session updates decode: commands, mode, options, title and usage, with unknown and malformed ones tolerated") {
            guard case .availableCommands(let commands) = try AgentWireChecks.update(#"{"sessionUpdate":"available_commands_update","availableCommands":[{"name":"compact","description":"Summarize","input":{"hint":"what to keep"}},{"name":"review","description":"Review","input":null},{"name":"context"},{"description":"no name"}]}"#) else {
                throw CheckFailure(description: "commands")
            }
            try expectEqual(commands, [AgentCommand(name: "compact", description: "Summarize", hint: "what to keep"), AgentCommand(name: "review", description: "Review"), AgentCommand(name: "context")])
            guard case .currentMode("plan") = try AgentWireChecks.update(#"{"sessionUpdate":"current_mode_update","currentModeId":"plan"}"#) else { throw CheckFailure(description: "mode") }
            guard case .configOptions(let options) = try AgentWireChecks.update(#"{"sessionUpdate":"config_option_update","configOptions":[\#(modelJSON),\#(futureJSON),{"bad":true}]}"#) else { throw CheckFailure(description: "options") }
            try expectEqual(options.map(\.id), ["model", "widget"])
            guard case .sessionInfo("Chart chat") = try AgentWireChecks.update(#"{"sessionUpdate":"session_info_update","title":"Chart chat","updatedAt":"2026-12-03T10:00:00Z"}"#) else { throw CheckFailure(description: "title") }
            guard case .sessionInfo(nil) = try AgentWireChecks.update(#"{"sessionUpdate":"session_info_update","title":null}"#) else { throw CheckFailure(description: "null title") }
            guard case .usage(let usage) = try AgentWireChecks.update(#"{"sessionUpdate":"usage_update","used":1200,"size":200000,"cost":{"amount":0.0123,"currency":"USD"}}"#) else { throw CheckFailure(description: "usage") }
            try expectEqual(usage, ContextUsage(used: 1200, size: 200_000, cost: 0.0123, currency: "USD"))
            guard case .usage(let free) = try AgentWireChecks.update(#"{"sessionUpdate":"usage_update","used":5,"size":10}"#) else { throw CheckFailure(description: "usage without cost") }
            try expect(free.cost == nil, "no cost unless the agent reports one")
            do {
                _ = try AgentWireChecks.update(#"{"sessionUpdate":"usage_update","used":-4,"size":10}"#)
                throw CheckFailure(description: "negative usage should throw")
            } catch is DecodingError {}
            let list: SessionList = try AgentWireChecks.decode(#"{"sessions":[{"sessionId":"a","cwd":"/w","title":"One","updatedAt":"2026-12-03T10:00:00.000Z"},{"cwd":"/w"},{"sessionId":"b","cwd":"/w","title":null,"updatedAt":"yesterday"}]}"#)
            try expectEqual(list.sessions.map(\.sessionId), ["a", "b"])
            try expect(list.sessions[0].updatedAt != nil && list.sessions[1].updatedAt == nil && list.sessions[1].title == nil, "dates parse, bad ones become nil")
        },
        Check(name: "Facts reducer applies each update kind and ignores unknown ones") {
            var facts = try build([modelJSON, modeJSON], modes: ModeState(current: "default", available: [SessionMode(id: "default", name: "Default"), SessionMode(id: "plan", name: "Plan")]))
            try expectEqual(facts.model?.selected, "opus")
            facts.apply(try updated(#"{"sessionUpdate":"available_commands_update","availableCommands":[{"name":"compact","description":"x"}]}"#))
            try expectEqual(facts.commands.map(\.name), ["compact"])
            facts.apply(try updated(#"{"sessionUpdate":"session_info_update","title":"Chart chat"}"#))
            facts.apply(try updated(#"{"sessionUpdate":"session_info_update","title":null}"#))
            try expectEqual(facts.title, "Chart chat")
            facts.apply(try updated(#"{"sessionUpdate":"usage_update","used":10,"size":100}"#))
            try expectEqual(facts.usage, ContextUsage(used: 10, size: 100))
            facts.apply(try updated(#"{"sessionUpdate":"current_mode_update","currentModeId":"plan"}"#))
            try expectEqual(facts.mode?.selected, "plan")
            try expectEqual(facts.modes?.current, "plan")
            let before = facts
            facts.apply(try updated(#"{"sessionUpdate":"brand_new","x":1}"#))
            facts.apply(try updated(#"{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":"hi"}}"#))
            facts.apply(try updated(#"{"sessionUpdate":"plan","entries":[]}"#))
            try expectEqual(facts, before)
            facts.apply(.history([SessionSummary(sessionId: "h", cwd: "/w")]))
            facts.apply(.reset)
            try expect(facts.options.isEmpty && facts.commands.isEmpty && facts.title == nil && facts.usage == nil && facts.modes == nil, "reset clears the session facts")
            try expectEqual(facts.history.map(\.sessionId), ["h"])
        },
        Check(name: "Menus: model, effort and mode come from categories, everything else selectable goes to More, unknown kinds are ignored") {
            let facts = try build([fastJSON, futureJSON, effortJSON, modeJSON, modelJSON, #"{"id":"agent","name":"Agent","type":"select","currentValue":"a","options":[{"value":"a","name":"A"}]}"#, #"{"id":"model2","name":"Second model","category":"model","type":"select","currentValue":"x","options":[{"value":"x","name":"X"}]}"#])
            try expectEqual(facts.model?.target, ChoiceTarget.option("model"))
            try expectEqual(facts.model?.choices.map(\.name), ["Opus", "Fable"])
            try expectEqual(facts.effort?.selectedName, "Max")
            try expectEqual(facts.mode?.target, ChoiceTarget.option("mode"))
            let more = facts.more
            try expectEqual(more.count, 3)
            try expectEqual(more.compactMap { control -> String? in
                if case .toggle(let toggle) = control { return toggle.title }
                if case .choice(let menu) = control { return menu.title }
                return nil
            }, ["Fast mode", "Agent", "Second model"])
            let legacy = try build([], modes: ModeState(current: "plan", available: [SessionMode(id: "default", name: "Default"), SessionMode(id: "plan", name: "Plan")]))
            try expectEqual(legacy.mode?.target, ChoiceTarget.legacyMode)
            try expectEqual(legacy.mode?.selectedName, "Plan")
            let bare = try build([])
            try expect(bare.model == nil && bare.effort == nil && bare.mode == nil && bare.more.isEmpty, "a bare agent offers no controls")
        },
        Check(name: "Choices are pending until the agent confirms, and the agent's answer wins") {
            var facts = try build([modelJSON, effortJSON])
            facts.apply(.choosing(.option("model"), value: "fable"))
            try expectEqual(facts.model?.selected, "fable")
            try expectEqual(facts.model?.isPending, true)
            let clamped = [try option(#"{"id":"model","name":"Model","category":"model","type":"select","currentValue":"fable","options":[{"value":"opus","name":"Opus"},{"value":"fable","name":"Fable"}]}"#), try option(#"{"id":"effort","name":"Effort","category":"thought_level","type":"select","currentValue":"low","options":[{"value":"low","name":"Low"}]}"#)]
            facts.apply(.settled(.option("model"), options: clamped))
            try expectEqual(facts.model?.isPending, false)
            try expectEqual(facts.effort?.selected, "low")
            try expectEqual(facts.effort?.choices.map(\.value), ["low"])
            facts.apply(.choosing(.option("model"), value: "opus"))
            facts.apply(.failed(.option("model")))
            try expectEqual(facts.model?.selected, "fable")
            facts.apply(.choosing(.option("model"), value: "opus"))
            facts.apply(try updated(#"{"sessionUpdate":"config_option_update","configOptions":[{"id":"model","name":"Model","category":"model","type":"select","currentValue":"opus","options":[{"value":"opus","name":"Opus"}]}]}"#))
            try expectEqual(facts.model?.isPending, false)
            try expectEqual(facts.model?.selected, "opus")
            try expect(facts.effort == nil, "an option the agent dropped is gone")
            facts.apply(.choosing(.option("model"), value: "fable"))
            facts.apply(.settled(.option("model"), options: nil))
            try expectEqual(facts.model?.selected, "fable")
            try expectEqual(facts.model?.isPending, false)
        },
        Check(name: "Mode stays in sync between the modes state and the mode option, and set_mode is applied on acknowledgement") {
            var both = try build([modeJSON], modes: ModeState(current: "default", available: [SessionMode(id: "default", name: "Default"), SessionMode(id: "plan", name: "Plan")]))
            both.apply(try updated(#"{"sessionUpdate":"current_mode_update","currentModeId":"plan"}"#))
            try expectEqual(both.mode?.selected, "plan")
            try expectEqual(both.modes?.current, "plan")
            var legacy = try build([], modes: ModeState(current: "default", available: [SessionMode(id: "default", name: "Default"), SessionMode(id: "plan", name: "Plan")]))
            legacy.apply(.choosing(.legacyMode, value: "plan"))
            try expectEqual(legacy.mode?.selected, "plan")
            try expectEqual(legacy.mode?.isPending, true)
            legacy.apply(.settled(.legacyMode, options: nil))
            try expectEqual(legacy.modes?.current, "plan")
            try expectEqual(legacy.mode?.isPending, false)
            legacy.apply(.choosing(.legacyMode, value: "default"))
            legacy.apply(.failed(.legacyMode))
            try expectEqual(legacy.mode?.selected, "plan")
            var toggled = try build([fastJSON])
            toggled.apply(.choosing(.option("fast_mode"), value: "true"))
            guard case .toggle(let pending)? = toggled.more.first else { throw CheckFailure(description: "toggle") }
            try expect(pending.isOn && pending.isPending, "pending toggle shows the requested state")
            toggled.apply(.settled(.option("fast_mode"), options: nil))
            guard case .toggle(let settled)? = toggled.more.first else { throw CheckFailure(description: "toggle") }
            try expect(settled.isOn && !settled.isPending, "acknowledged toggle sticks")
        },
        Check(name: "Remembered choices restore only what is still offered and differs") {
            var remembered = RememberedChoices()
            remembered.remember(.model, "fable")
            remembered.remember(.thoughtLevel, "max")
            remembered.remember(.mode, "plan")
            remembered.remember(.other, "ignored")
            try expectEqual(remembered.values.count, 3)
            let facts = try build([modelJSON, effortJSON, modeJSON])
            let step = remembered.restoreStep(for: .model, in: facts)
            try expectEqual(step?.value, "fable")
            try expectEqual(step?.target, ChoiceTarget.option("model"))
            try expect(remembered.restoreStep(for: .thoughtLevel, in: facts) == nil, "already on max")
            try expectEqual(remembered.restoreStep(for: .mode, in: facts)?.value, "plan")
            var gone = RememberedChoices()
            gone.remember(.model, "retired-model")
            try expect(gone.restoreStep(for: .model, in: facts) == nil, "a value the agent no longer offers is skipped")
            let none = try build([])
            try expect(remembered.restoreStep(for: .model, in: none) == nil, "no menu, no step")
            let data = try JSONEncoder().encode(remembered)
            try expectEqual(try JSONDecoder().decode(RememberedChoices.self, from: data), remembered)
        },
        Check(name: "Replayed history rebuilds user lines, shows attachments by name and ignores user echoes outside a replay") {
            var transcript = Transcript()
            let echo = SessionUpdate.userMessage(.text("typed live"))
            transcript.apply(echo)
            try expect(transcript.items.isEmpty, "a live user echo is not duplicated")
            transcript.apply(.userMessage(.text("Earlier ")), replaying: true)
            transcript.apply(.userMessage(.text("question")), replaying: true)
            transcript.apply(.userMessage(.resource(ResourceContents(uri: "nativeview://chart-summary/COINBASE_BTC-USD_5m.csv", text: "Chart: huge summary", mimeType: "text/plain"))), replaying: true)
            transcript.apply(.agentMessage(.text("Answer")), replaying: true)
            transcript.apply(.userMessage(.text("Second")), replaying: true)
            try expectEqual(transcript.items.map(\.kind), [.user("Earlier question"), .attachment("COINBASE_BTC-USD_5m.csv"), .agent("Answer"), .user("Second")])
            try expectEqual(transcript.firstPrompt, "Earlier question")
        },
        Check(name: "Usage label is compact and shows cost only when reported") {
            try expectEqual(ContextUsage(used: 48_200, size: 200_000, cost: 0.31, currency: "USD").label, "48k / 200k (24%) · $0.31")
            try expectEqual(ContextUsage(used: 950, size: 8000).label, "950 / 8.0k (12%)")
            try expectEqual(ContextUsage(used: 1_250_000, size: 1_000_000).label, "1.2M / 1.0M (100%)")
            try expectEqual(ContextUsage(used: 5, size: 0).fraction, 0)
            try expectEqual(ContextUsage(used: 10, size: 100, cost: 1.5, currency: "EUR").label, "10 / 100 (10%) · 1.50 EUR")
        },
        Check(name: "Slash menu filters by prefix, then name, then description, and merges the client command") {
            let commands = [AgentCommand(name: "compact", description: "Summarize the conversation", hint: "what to keep"), AgentCommand(name: "review", description: "Review changes"), AgentCommand(name: "context", description: "Show usage"), AgentCommand(name: "init", description: "Compact notes for the repo")]
            try expectEqual(SlashMenu.query(in: "/co"), "co")
            try expect(SlashMenu.query(in: "hello") == nil && SlashMenu.query(in: "/compact now") == nil && SlashMenu.query(in: " /x") == nil, "only a leading slash with no space opens the menu")
            let all = SlashMenu.entries(for: "/", commands: commands)
            try expectEqual(all.map(\.name), ["analyze", "compact", "review", "context", "init"])
            try expectEqual(all.first?.source, .client(.analyzeChart))
            try expectEqual(SlashMenu.entries(for: "/co", commands: commands).map(\.name), ["compact", "context", "init"])
            try expectEqual(SlashMenu.entries(for: "/view", commands: commands).map(\.name), ["review"])
            try expectEqual(SlashMenu.entries(for: "/zzz", commands: commands).count, 0)
            try expectEqual(SlashMenu.entries(for: "/ana", commands: commands).map(\.name), ["analyze"])
            try expectEqual(SlashMenu.entries(for: "/COMP", commands: commands).map(\.name), ["compact", "init"])
            try expectEqual(all[1].completion, "/compact ")
            try expectEqual(all[1].hint, "what to keep")
            try expect(SlashMenu.entries(for: "plain", commands: commands).isEmpty, "no menu without a slash")
        },
    ]
}
