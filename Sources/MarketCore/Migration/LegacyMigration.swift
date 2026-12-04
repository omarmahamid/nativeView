import Foundation

public enum LegacyMigration {
    public static func runAtLaunch(fileManager: FileManager = .default, defaults: UserDefaults = .standard) {
        let folder = SupportFolderMigration.run(
            legacy: AppDirectories.legacySupport(fileManager: fileManager),
            current: AppDirectories.support(fileManager: fileManager),
            fileManager: fileManager
        )
        if case .moveFailed(let reason) = folder {
            FileHandle.standardError.write(Data("Tickwise: could not move the old data folder, leaving it in place: \(reason)\n".utf8))
        }
        let legacyValues = defaults.persistentDomain(forName: LegacyNames.defaultsDomain) ?? [:]
        DefaultsMigration.run(into: defaults, legacyValues: legacyValues)
    }
}
