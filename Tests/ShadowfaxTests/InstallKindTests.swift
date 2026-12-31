import Foundation
@testable import Shadowfax
import Testing

struct InstallKindTests {
    @Test(arguments: [InstallKind.simulator, .provisioned, .testFlight, .other])
    func `the package starts in a test install`(kind: InstallKind) {
        #expect(kind.mayStart)
    }

    @Test(arguments: [InstallKind.appStore, .marketplace, .web, .newer])
    func `the package stays shut in a customer's install, and in a kind nobody has looked at`(kind: InstallKind) {
        #expect(!kind.mayStart)
    }

    /// What the app holds as `embedded.mobileprovision`, made up: the real one is signed around the same text.
    @Test(arguments: [
        ("<key>ProvisionedDevices</key><array><string>made-up</string></array>", InstallKind.provisioned),
        ("<key>ProvisionsAllDevices</key><true/>", .provisioned),
        ("<key>Name</key><string>ProvisionedDevices</string>", nil),
        ("<key>Entitlements</key><dict/>", nil),
        ("", nil),
    ])
    func `only a profile that lists devices or is for all of them tells at once`(
        profile: String, told: InstallKind?,
    ) throws {
        let app = try App()
        defer { app.end() }
        try app.write("0\u{1}<plist><dict>\(profile)</dict></plist>\u{2}", at: "embedded.mobileprovision")

        #expect(try app.kind() == told)
    }

    @Test func `an app with no profile tells nothing at once`() throws {
        let app = try App()
        defer { app.end() }

        #expect(try app.kind() == nil)
    }

    @Test func `a profile that can't be read counts as none`() throws {
        let app = try App()
        defer { app.end() }
        // A folder by the profile's name: there is something, and it can't be read as a file.
        try FileManager.default.createDirectory(
            at: app.folder.appending(path: "embedded.mobileprovision"), withIntermediateDirectories: true,
        )

        #expect(try app.kind() == nil)
    }

    #if os(macOS)
        @Test func `where the system has no way to ask, there is no answer`() async {
            #expect(await InstallKind.asked() == nil)
        }
    #endif

    /// An app's folder, made by hand.
    private struct App {
        let folder = URL.temporaryDirectory.appending(path: "shadowfax-install-\(UUID().uuidString)")

        init() throws {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }

        func write(_ text: String, at name: String) throws {
            try Data(text.utf8).write(to: folder.appending(path: name))
        }

        func kind() throws -> InstallKind? {
            try InstallKind.atOnce(in: #require(Bundle(url: folder)))
        }

        func end() {
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
