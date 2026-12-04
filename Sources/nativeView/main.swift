import Foundation

let arguments = CommandLine.arguments
if let flag = arguments.firstIndex(of: "--snapshot") {
    guard arguments.indices.contains(flag + 1) else {
        FileHandle.standardError.write(Data("usage: nativeView --snapshot <output-dir>\n".utf8))
        exit(2)
    }
    exit(SnapshotRenderer.run(directory: URL(fileURLWithPath: arguments[flag + 1], isDirectory: true)))
}
NativeViewApp.main()
