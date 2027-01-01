import Foundation

/// Every word the composer and its menu row show, and nowhere else. They are looked up as the core's are, in the
/// **app's** String Catalog named `Shadowfax`, and have their lines in the one an app copies, `Shadowfax.xcstrings`
/// beside the core's sources.
enum ReportsWords {
    static var reportIssue: LocalizedStringResource {
        LocalizedStringResource("Report an issue", table: table)
    }

    static var reportIssueDetail: LocalizedStringResource {
        LocalizedStringResource("A picture of this screen, and what you add", table: table)
    }

    static var newReport: LocalizedStringResource {
        LocalizedStringResource("New report", table: table)
    }

    static var to: LocalizedStringResource {
        LocalizedStringResource("To", table: table)
    }

    static var share: LocalizedStringResource {
        LocalizedStringResource("Share", table: table)
    }

    static var prompt: LocalizedStringResource {
        LocalizedStringResource("What happened? What did you expect?", table: table)
    }

    static var send: LocalizedStringResource {
        LocalizedStringResource("Send", table: table)
    }

    static var asCaptured: LocalizedStringResource {
        LocalizedStringResource("As captured", table: table)
    }

    static var details: LocalizedStringResource {
        LocalizedStringResource("Details", table: table)
    }

    static var open: LocalizedStringResource {
        LocalizedStringResource("Open", table: table)
    }

    static func open(_ title: String) -> LocalizedStringResource {
        LocalizedStringResource("Open \(title)", table: table)
    }

    static func remove(_ title: String) -> LocalizedStringResource {
        LocalizedStringResource("Remove \(title)", table: table)
    }

    static var gettingReady: LocalizedStringResource {
        LocalizedStringResource("Getting this ready…", table: table)
    }

    static var failed: LocalizedStringResource {
        LocalizedStringResource("This couldn’t be made, so it won’t be sent.", table: table)
    }

    static func unreadable(_ title: String) -> LocalizedStringResource {
        LocalizedStringResource("“\(title)” couldn’t be read.", table: table)
    }

    static var nothingYet: LocalizedStringResource {
        LocalizedStringResource("There is nothing to send yet. Write a line.", table: table)
    }

    static func parts(_ count: Int, _ size: String) -> LocalizedStringResource {
        count == 1
            ? LocalizedStringResource("1 part, \(size).", table: table)
            : LocalizedStringResource("\(count) parts, \(size).", table: table)
    }

    static func goesToo(_ model: String, _ system: String) -> LocalizedStringResource {
        LocalizedStringResource("The iPhone model (\(model)), iOS \(system) and the date go with it.", table: table)
    }

    static var staysHere: LocalizedStringResource {
        LocalizedStringResource("Nothing leaves this phone until you tap Send.", table: table)
    }

    static var sending: LocalizedStringResource {
        LocalizedStringResource("Sending", table: table)
    }

    static var stop: LocalizedStringResource {
        LocalizedStringResource("Stop", table: table)
    }

    static var sent: LocalizedStringResource {
        LocalizedStringResource("Report sent", table: table)
    }

    static var sentDetail: LocalizedStringResource {
        LocalizedStringResource("It went through the share sheet.", table: table)
    }

    static var done: LocalizedStringResource {
        LocalizedStringResource("Done", table: table)
    }

    static var notSent: LocalizedStringResource {
        LocalizedStringResource("Not sent", table: table)
    }

    static var notSentDetail: LocalizedStringResource {
        LocalizedStringResource("Nothing was sent, and the report is still here.", table: table)
    }

    static var tryAgain: LocalizedStringResource {
        LocalizedStringResource("Try again", table: table)
    }

    static var back: LocalizedStringResource {
        LocalizedStringResource("Back to the report", table: table)
    }

    private static let table = "Shadowfax"
}
