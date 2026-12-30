import Foundation

/// A report that is ready to leave the phone: what a destination is given.
public struct Report: Sendable {
    /// The whole report as one zip file on this phone, in the form `docs/report-format.md` describes.
    ///
    /// It lasts while the report is being delivered. Copy it if you need it for longer.
    public let archive: URL

    package init(archive: URL) {
        self.archive = archive
    }
}
