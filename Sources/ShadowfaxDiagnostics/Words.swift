import Foundation
import Shadowfax

/// Every word the ready-made diagnostics show, and nowhere else. Each is written and looked up as the core's are
/// (the core's `Words.swift`), and has its lines in the `Shadowfax.xcstrings` beside the core's sources.
enum DiagnosticsWords {
    static var slowAnimations: LocalizedStringResource {
        Language.word("Slow animations", [.he: "אנימציות איטיות"])
    }

    static var slowAnimationsDetail: LocalizedStringResource {
        Language.word("Sheets and pushes, at a fifth of their speed", [
            .he: "חלונות ומעברים בין מסכים, בחמישית מהמהירות",
        ])
    }

    static var buildAndDevice: LocalizedStringResource {
        Language.word("Build and device", [.he: "גרסה ומכשיר"])
    }

    static var version: LocalizedStringResource {
        Language.word("Version", [.he: "גרסה"])
    }

    static var number: LocalizedStringResource {
        Language.word("Build", [.he: "מספר Build"])
    }

    static var model: LocalizedStringResource {
        Language.word("Model", [.he: "דגם"])
    }

    static var system: LocalizedStringResource {
        Language.word("iOS", [.he: "iOS"])
    }

    static var copyBuild: LocalizedStringResource {
        Language.word("Copy build and device", [.he: "העתקת פרטי הגרסה והמכשיר"])
    }

    static var copied: LocalizedStringResource {
        Language.word("Copied", [.he: "הועתק"])
    }
}
