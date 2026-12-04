import Foundation
import MarketCore

let arguments = CommandLine.arguments
if let flag = arguments.firstIndex(of: "--snapshot") {
    guard arguments.indices.contains(flag + 1) else {
        FileHandle.standardError.write(Data("usage: Tickwise --snapshot <output-dir>\n".utf8))
        exit(2)
    }
    exit(SnapshotRenderer.run(directory: URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)))
}
LegacyMigration.runAtLaunch()
TickwiseApp.main()
