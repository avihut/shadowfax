// Temporary, for V1.7: where a row says it lies, written to the file a tap test names. Taken out once read.
import SwiftUI

extension View {
    func measured(_ name: String) -> some View {
        onGeometryChange(for: String.self) { proxy in
            func span(_ frame: CGRect?) -> String {
                frame.map { "\(Int($0.minY.rounded()))..\(Int($0.maxY.rounded()))" } ?? "nil"
            }
            let insets = proxy.safeAreaInsets
            return "\(name): global \(span(proxy.frame(in: .global))), inScroll \(span(proxy.frame(in: .scrollView))), "
                + "bounds \(span(proxy.bounds(of: .scrollView))), safe \(Int(insets.top))/\(Int(insets.bottom))"
        } action: { line in
            guard let path = ProcessInfo.processInfo.environment["TRAIL_LOG_MEASURE"] else { return }
            let old = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
            try? (old + line + "\n").write(toFile: path, atomically: true, encoding: .utf8)
        }
    }
}
