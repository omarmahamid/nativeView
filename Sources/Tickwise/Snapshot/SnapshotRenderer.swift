import AppKit
import SwiftUI

@MainActor
enum SnapshotRenderer {
    private static let schemes: [(name: String, scheme: ColorScheme, appearance: NSAppearance.Name)] = [
        ("light", .light, .aqua),
        ("dark", .dark, .darkAqua),
    ]

    static func run(directory: URL) -> Int32 {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        } catch {
            FileHandle.standardError.write(Data("snapshot: cannot create \(directory.path): \(error.localizedDescription)\n".utf8))
            return 1
        }
        NSApplication.shared.setActivationPolicy(.prohibited)
        var failures = 0
        for scheme in schemes {
            NSApp.appearance = NSAppearance(named: scheme.appearance)
            for scene in SnapshotScenes.chartScenes() {
                failures += write(ChartSceneView(scene: scene), name: "\(scene.name)-\(scheme.name)", scheme: scheme.scheme, in: directory)
            }
            failures += write(TranscriptSceneView(), name: "claude-markdown-\(scheme.name)", scheme: scheme.scheme, in: directory)
            failures += write(AddSymbolSceneView(), name: "add-symbol-bare-ticker-\(scheme.name)", scheme: scheme.scheme, in: directory)
            for scene in AgentSnapshotScenes.all() {
                failures += write(AgentSceneView(scene: scene), name: "\(scene.name)-\(scheme.name)", scheme: scheme.scheme, in: directory)
            }
        }
        return failures == 0 ? 0 : 1
    }

    private static func write(_ view: some View, name: String, scheme: ColorScheme, in directory: URL) -> Int {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, scheme))
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:])
        else {
            FileHandle.standardError.write(Data("snapshot: could not render \(name)\n".utf8))
            return 1
        }
        do {
            try png.write(to: directory.appendingPathComponent("\(name).png"))
            print("wrote \(name).png")
            return 0
        } catch {
            FileHandle.standardError.write(Data("snapshot: could not write \(name): \(error.localizedDescription)\n".utf8))
            return 1
        }
    }
}
