import Foundation
import MarketCore

public enum ToolSocketPath {
    public static let environmentKey = "NATIVEVIEW_SOCKET"

    public static var standard: String {
        AppDirectories.support().appendingPathComponent("tools.sock").path
    }

    public static func resolved(environment: [String: String] = ProcessInfo.processInfo.environment) -> String {
        guard let custom = environment[environmentKey], !custom.isEmpty else { return standard }
        return custom
    }
}
