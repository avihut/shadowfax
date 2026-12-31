// No `@testable` here: this is a trigger as an app would write one, from the public interface alone.
import Shadowfax

/// A made-up trigger. It opens the menu when somebody rings.
final class Doorbell: DebugExtension {
    private weak var menu: Shadowfax?
    private(set) var attachments = 0

    func attach(to menu: Shadowfax) {
        self.menu = menu
        attachments += 1
    }

    func ring() {
        menu?.open()
    }
}
