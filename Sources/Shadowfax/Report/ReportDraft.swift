import Foundation

/// The report being collected: what an extension puts into it.
///
/// Each part is either in the report from the start (`add`), or only offered (`offer`), and then it is made when
/// the reporter asks for it and not before.
/// The title is what the reporter reads beside the part, so write it for them.
public struct ReportDraft: Sendable {
    package private(set) var parts: [ReportPart] = []

    package init() {}

    /// Puts named values in the report. They keep the order you write them in.
    public mutating func add(_ title: String, _ values: ReportValues) {
        attach(title, .values(values))
    }

    /// Puts text in the report.
    public mutating func add(_ title: String, _ text: String) {
        attach(title, .text(text))
    }

    /// Puts in the report text that takes a while to make. It is in the report from the start, as what ``add(_:_:)``
    /// puts there is, and `make` runs right after the report is collected. The composer shows the part as being made
    /// until then, and a part that `make` throws for says that it couldn't be made.
    ///
    /// `make` runs on the main actor. Slow work belongs in an `async` function that runs off it, such as a
    /// `@concurrent` one, which `make` awaits.
    public mutating func add(_ title: String, _ make: @escaping @MainActor () async throws -> String) {
        parts.append(ReportPart(title: title, isOffered: false) { try await .text(make()) })
    }

    /// Puts a file in the report: a picture, a recording or any other, told apart by the file name's extension.
    ///
    /// The package copies the file right after the report is collected, and sends the copy, so leave the file in
    /// place until then. It stays yours: the package never changes or deletes it.
    public mutating func add(_ title: String, _ file: URL) {
        attach(title, .file(file))
    }

    /// Offers named values. `make` runs when the reporter asks for them, and may throw.
    /// The composer neither shows nor sends an offered part yet.
    ///
    /// `make` runs on the main actor. Slow work belongs in an `async` function that runs off it, such as a
    /// `@concurrent` one, which `make` awaits.
    public mutating func offer(_ title: String, _ make: @escaping @MainActor () async throws -> ReportValues) {
        parts.append(ReportPart(title: title, isOffered: true) { try await .values(make()) })
    }

    /// Offers text. `make` runs when the reporter asks for it, and may throw.
    /// The composer neither shows nor sends an offered part yet.
    ///
    /// `make` runs on the main actor. Slow work belongs in an `async` function that runs off it, such as a
    /// `@concurrent` one, which `make` awaits.
    public mutating func offer(_ title: String, _ make: @escaping @MainActor () async throws -> String) {
        parts.append(ReportPart(title: title, isOffered: true) { try await .text(make()) })
    }

    /// Offers a file. `make` runs when the reporter asks for it, and may throw.
    /// The composer neither shows nor sends an offered part yet.
    ///
    /// The package sends a copy of the file that `make` returns, and deletes only its own copy. A file that `make`
    /// writes for this is yours to delete.
    ///
    /// `make` runs on the main actor. Slow work belongs in an `async` function that runs off it, such as a
    /// `@concurrent` one, which `make` awaits.
    public mutating func offer(_ title: String, _ make: @escaping @MainActor () async throws -> URL) {
        parts.append(ReportPart(title: title, isOffered: true) { try await .file(make()) })
    }

    private mutating func attach(_ title: String, _ content: ReportContent) {
        parts.append(ReportPart(title: title, isOffered: false) { content })
    }
}

/// One part of a draft, and how to get what is in it.
package struct ReportPart: Sendable {
    package let title: String
    /// Whether it waits for the reporter to ask for it.
    package let isOffered: Bool
    package let content: @MainActor @Sendable () async throws -> ReportContent
}

/// What is in a part.
package enum ReportContent: Sendable {
    case values(ReportValues)
    case text(String)
    case file(URL)
}
