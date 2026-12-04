import Foundation

public enum AppDirectories {
    public static func support(fileManager: FileManager = .default) -> URL {
        base(fileManager).appendingPathComponent("Tickwise", isDirectory: true)
    }

    public static func legacySupport(fileManager: FileManager = .default) -> URL {
        base(fileManager).appendingPathComponent(LegacyNames.supportFolder, isDirectory: true)
    }

    private static func base(_ fileManager: FileManager) -> URL {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
    }
}
