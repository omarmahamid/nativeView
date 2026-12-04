import Foundation

let live = CommandLine.arguments.contains("--live")
let checks = live
    ? LiveChecks.all
    : IndicatorChecks.all + ParserChecks.all + StateChecks.all + RouterChecks.all
exit(await run(checks))
