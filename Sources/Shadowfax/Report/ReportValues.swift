import Foundation

/// Named values of the app's own, for a report: `["smoothing": 4.5, "raw points": true]`.
///
/// The order is the order you write them in. Each value is read when this is made. Numbers and Booleans stay what
/// they are, a date is written in UTC, and anything else is written as its `description`.
public struct ReportValues: ExpressibleByDictionaryLiteral, Sendable {
    package let entries: [ReportEntry]

    /// Makes the values from a dictionary literal. A name written twice is kept twice.
    public init(dictionaryLiteral elements: (String, any CustomStringConvertible)...) {
        self.init(elements)
    }

    /// Makes the values from pairs of a name and a value, for names, or a number of values, that are known only
    /// while the app runs: `ReportValues(kinds.map { ($0.name, $0.count) })`.
    ///
    /// The order is the sequence's, so sort a `Dictionary` first. A name that comes twice is kept twice.
    public init(_ pairs: some Sequence<(String, any CustomStringConvertible)>) {
        entries = pairs.map { ReportEntry(name: $0.0, value: ReportValue($0.1)) }
    }
}

/// One name and its value.
package struct ReportEntry: Encodable, Sendable {
    package let name: String
    package let value: ReportValue
}

/// A value as the report writes it.
package enum ReportValue: Encodable, Sendable, Equatable {
    case text(String)
    case whole(Int)
    case number(Double)
    case flag(Bool)

    init(_ value: any CustomStringConvertible) {
        self = switch value {
        case let flag as Bool: .flag(flag)
        case let date as Date: .text(date.formatted(.iso8601))
        // A whole number too large for `Int`, and a number JSON has no word for (NaN, infinity), stay text.
        case is any BinaryInteger: Int(value.description).map(Self.whole) ?? .text(value.description)
        // Read back from its own description, so that a `Float` 0.1 isn't written as 0.10000000149.
        case is any BinaryFloatingPoint:
            Double(value.description).flatMap { $0.isFinite ? .number($0) : nil } ?? .text(value.description)
        default: .text(value.description)
        }
    }

    package func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .text(text): try container.encode(text)
        case let .whole(number): try container.encode(number)
        case let .number(number): try container.encode(number)
        case let .flag(flag): try container.encode(flag)
        }
    }
}
