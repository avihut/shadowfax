#if os(macOS)
    import Foundation
    import Testing

    private let check = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appending(path: "tools/reasons.sh")

    /// Compiles the source for iOS, as the gate's build does, and reads the object with the check.
    private func read(_ source: String, as product: String = "Planted") throws -> (code: Int32, output: String) {
        let folder = URL.temporaryDirectory.appending(path: "shadowfax-reasons-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "\(product).swift")
        let object = folder.appending(path: "\(product).o")
        try Data(source.utf8).write(to: file)
        let made = try run("/usr/bin/xcrun", [
            "--sdk", "iphoneos", "swiftc", "-target", "arm64-apple-ios26.0", "-parse-as-library", "-O",
            "-module-name", product, "-emit-object", "-o", object.path, file.path,
        ])
        try #require(made.code == 0, "\(made.output)")
        return try run("/bin/bash", [check.path, object.path])
    }

    struct ReasonsCheckTests {
        @Test func `code that uses nothing of the list passes, and the check says what it read`() throws {
            let read = try read("""
            import Foundation
            public func size(of file: URL) throws -> Int {
                try file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]).fileSize ?? 0
            }
            """)

            #expect(read.code == 0, "\(read.output)")
            #expect(read.output.contains("nothing of Apple's required-reason list in: Planted"), "\(read.output)")
        }

        /// One use of each category, and of each way a use shows: a constant, a C function, a method, a class and
        /// SwiftUI's wrapper.
        @Test(arguments: [
            ("_ = UserDefaults.standard.bool(forKey: \"seen\")", "UserDefaults  UserDefaults"),
            ("_ = ProcessInfo.processInfo.systemUptime", "SystemBootTime  ProcessInfo.systemUptime"),
            ("_ = mach_absolute_time()", "SystemBootTime  mach_absolute_time"),
            (
                "_ = try? file.resourceValues(forKeys: [.contentModificationDateKey])",
                "FileTimestamp  URLResourceKey.contentModificationDateKey",
            ),
            (
                "_ = try? file.resourceValues(forKeys: [.isRegularFileKey]).creationDate",
                "FileTimestamp  URLResourceKey.creationDateKey",
            ),
            (
                "_ = try? FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate]",
                "FileTimestamp  FileAttributeKey.modificationDate",
            ),
            ("var s = stat(); _ = stat(file.path, &s)", "FileTimestamp  stat"),
            ("var s = statfs(); _ = statfs(file.path, &s)", "DiskSpace  statfs"),
            (
                "_ = try? file.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])",
                "DiskSpace  URLResourceKey.volumeAvailableCapacityForImportantUsageKey",
            ),
            (
                "_ = try? FileManager.default.attributesOfFileSystem(forPath: file.path)[.systemFreeSize]",
                "DiskSpace  FileAttributeKey.systemFreeSize",
            ),
            (
                "Task { @MainActor in _ = UITextInputMode.activeInputModes }",
                "ActiveKeyboards  UITextInputMode.activeInputModes",
            ),
            (
                "Task { @MainActor in _ = UIDocument(fileURL: file).fileModificationDate }",
                "FileTimestamp  UIDocument.fileModificationDate",
            ),
        ])
        func `a planted use is named, with its product`(use: String, named: String) throws {
            let read = try read("""
            import UIKit
            public func planted(_ file: URL) {
                \(use)
            }
            """)

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("Planted  \(named)"), "\(read.output)")
        }

        @Test func `a setting kept by SwiftUI is a use of UserDefaults`() throws {
            let read = try read("""
            import SwiftUI
            public struct Planted: View {
                @AppStorage("seen") private var seen = false
                public init() {}
                public var body: some View { Toggle("Seen", isOn: $seen) }
            }
            """)

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("Planted  UserDefaults  SwiftUI.AppStorage"), "\(read.output)")
        }

        /// One that the app hands over never names the class: its type shows in the names of the code that takes
        /// it, and its calls in the methods they send.
        @Test(arguments: [
            ("defaults.set(true, forKey: \"seen\")", "UserDefaults.writing"),
            ("_ = defaults.bool(forKey: \"seen\")", "UserDefaults.reading"),
            ("defaults.set(\"yes\" as Any?, forKey: \"seen\")", "UserDefaults.handed-over"),
        ])
        func `a UserDefaults that the app hands over is named too`(use: String, named: String) throws {
            let read = try read("""
            import Foundation
            public func planted(_ defaults: UserDefaults) {
                \(use)
            }
            """)

            #expect(read.code == 1, "\(read.output)")
            #expect(read.output.contains("Planted  UserDefaults  \(named)"), "\(read.output)")
        }

        @Test(arguments: ["Nowhere.o", "Words.o", "."])
        func `what can't be read as built code fails, and is never called clean`(path: String) throws {
            let folder = URL.temporaryDirectory.appending(path: "shadowfax-reasons-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            try Data("UserDefaults".utf8).write(to: folder.appending(path: "Words.o"))

            let read = try run("/bin/bash", [check.path, folder.appending(path: path).path])

            #expect(read.code == 2, "\(read.output)")
            #expect(!read.output.contains("nothing of Apple's"))
        }

        @Test func `with nothing to read it fails`() throws {
            #expect(try run("/bin/bash", [check.path]).code == 2)
        }
    }
#endif
