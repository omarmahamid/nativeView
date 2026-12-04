import Foundation

public enum SupportFolderMigration {
    public enum Action: Equatable, Sendable {
        case moveLegacyToCurrent
        case leaveAlone
    }

    public enum Outcome: Equatable, Sendable {
        case moved
        case leftAlone
        case moveFailed(String)
    }

    public static func decide(legacyExists: Bool, currentExists: Bool) -> Action {
        legacyExists && !currentExists ? .moveLegacyToCurrent : .leaveAlone
    }

    @discardableResult
    public static func run(legacy: URL, current: URL, fileManager: FileManager = .default) -> Outcome {
        let action = decide(
            legacyExists: fileManager.fileExists(atPath: legacy.path),
            currentExists: fileManager.fileExists(atPath: current.path)
        )
        guard action == .moveLegacyToCurrent else { return .leftAlone }
        do {
            try fileManager.moveItem(at: legacy, to: current)
            return .moved
        } catch {
            return .moveFailed(error.localizedDescription)
        }
    }
}
