import Foundation

/// The repository, found from this file.
let repository = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

let readReport = repository.appending(path: "tools/read-report")

/// An empty folder of a test's own.
func scratchFolder() throws -> URL {
    let folder = URL.temporaryDirectory.appending(path: "shadowfax-test-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

/// Runs a tool and gives its exit code and everything it wrote, errors included.
func run(_ tool: URL, _ arguments: [String], in directory: URL? = nil) throws -> (code: Int32, output: String) {
    let process = Process()
    let pipe = Pipe()
    process.executableURL = tool
    process.arguments = arguments
    process.currentDirectoryURL = directory
    process.standardOutput = pipe
    process.standardError = pipe
    try process.run()
    let output = try pipe.fileHandleForReading.readToEnd() ?? Data()
    process.waitUntilExit()
    return (process.terminationStatus, String(bytes: output, encoding: .utf8) ?? "")
}

/// Every file under a folder, as paths from it, sorted.
func files(under folder: URL) -> [String] {
    let found = FileManager.default.enumerator(atPath: folder.path)?.allObjects as? [String] ?? []
    return found.filter { path in
        var isFolder: ObjCBool = false
        FileManager.default.fileExists(atPath: folder.appending(path: path).path, isDirectory: &isFolder)
        return !isFolder.boolValue
    }.sorted()
}
