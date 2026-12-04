import Foundation

let arguments = CommandLine.arguments
if let flag = arguments.firstIndex(of: "--fake-acp-agent") {
    let scenario = arguments.indices.contains(flag + 1) ? arguments[flag + 1] : "happy"
    await FakeAgent(scenario: scenario).run()
    exit(0)
}

let live = arguments.contains("--live")
let checks = live
    ? LiveChecks.all
    : IndicatorChecks.all + ParserChecks.all + StateChecks.all + RouterChecks.all
        + AgentWireChecks.all + ExportChecks.all + AgentSessionChecks.all
        + ToolDispatcherChecks.all + ToolSocketChecks.all + McpChecks.all + ToolWiringChecks.all
exit(await run(checks))
