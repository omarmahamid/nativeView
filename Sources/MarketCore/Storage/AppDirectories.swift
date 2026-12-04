import Foundation

public enum AppDirectories {
    public static func support(fileManager: FileManager = .default) -> URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
        return base.appendingPathComponent("nativeView", isDirectory: true)
    }
}
