import Foundation

public extension Shadowfax {
    /// Puts up the system's share sheet for a file, over whatever is up: a screen, a sheet, the menu itself. For an
    /// app that shares a file from outside the menu. It also works while no scene of the app is in front, and the
    /// sheet is then there when one is.
    ///
    /// - Parameters:
    ///   - file: The file, by its full path.
    ///   - removingAfterwards: The package removes the file once the sheet closes. Say true only for a file made for
    ///     this one time, such as a copy in the temporary folder, and never for the app's own data or a document of
    ///     the person's. A folder is never removed.
    /// - Returns: False when there is nothing to show the sheet from, or no file: nothing was shown, and nothing is
    ///   removed.
    @discardableResult
    func share(_ file: URL, removingAfterwards: Bool = false) -> Bool {
        ShareSheet.show(file) {
            if removingAfterwards {
                remove(handedOver: file)
            }
        }
    }
}
