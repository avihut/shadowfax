import SwiftUI

/// A slider with its title and its value, written by the app.
///
/// ```swift
/// SliderRow("Smoothing", value: $values.smoothing, in: 1...30, step: 1, id: "menu.smoothing") {
///     "\(Int($0))°"
/// }
/// ```
public struct SliderRow: View {
    private let title: LocalizedStringResource
    @Binding private var value: Double
    private let range: ClosedRange<Double>
    private let step: Double?
    private let id: String
    private let text: (Double) -> String
    @Environment(\.isEnabled) private var isEnabled

    /// Makes the row.
    ///
    /// - Parameters:
    ///   - title: What the value is.
    ///   - value: The app's value. It is written only when the slider is moved.
    ///   - range: The ends of the slider. With no length between them the value is shown and the slider can't be
    ///     moved.
    ///   - step: The distance between two places the slider stops at. It moves freely without one, or with one of 0
    ///     or less. With one longer than the range it can't be moved.
    ///   - id: The slider's identifier for UI tests, such as `menu.smoothing`. The value's is `<id>.value`.
    ///   - text: Writes the value as the row shows it: `12°`, `1.50`, `80%`. It reads left to right.
    public init(
        _ title: LocalizedStringResource,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double? = nil,
        id: String,
        text: @escaping (Double) -> String,
    ) {
        self.title = title
        _value = value
        self.range = range
        self.step = step
        self.id = id
        self.text = text
    }

    /// The title and the value, over the slider.
    public var body: some View {
        let written = text(value)
        VStack(alignment: .leading) {
            LabeledContent {
                // Isolated as left to right, so that in a right-to-left row the sign stays where the app put it.
                Text(verbatim: "\u{2066}\(written)\u{2069}")
                    .monospacedDigit()
                    .accessibilityLabel(written)
                    .accessibilityIdentifier("\(id).value")
            } label: {
                Text(title)
                    .foregroundStyle(isEnabled ? .primary : .secondary) // pale with its slider
            }
            slider
                .accessibilityLabel(Text(title))
                .accessibilityValue(written)
                .accessibilityIdentifier(id)
        }
    }

    @ViewBuilder
    private var slider: some View {
        let moved = Binding(get: { value }, set: { value = Self.rounded(Self.stepped($0, by: step, in: range)) })
        switch Self.travel(step: step, in: range) {
        case .none:
            // SwiftUI's `Slider` stops the app on a range of no length with a step: it is given one of its own.
            Slider(value: .constant(0), in: 0 ... 1)
                .disabled(true)
        case .free:
            Slider(value: moved, in: range)
        case let .steps(step):
            Slider(value: moved, in: range, step: step)
        }
    }

    /// How the slider can be moved.
    enum Travel: Equatable {
        case none
        case free
        case steps(Double)
    }

    static func travel(step: Double?, in range: ClosedRange<Double>) -> Travel {
        let length = range.upperBound - range.lowerBound
        guard length > 0 else { return .none }
        guard let step, step > 0 else { return .free }
        // A step as long as the range may come out a hair longer: 3 × 0.1 is more than 0.3.
        return step <= length * (1 + 1e-9) ? .steps(min(step, length)) : .none
    }

    /// The nearest place on the steps, counted from the lower end. iOS 26.0 is reported to leave a slider's `step`
    /// out, so the row holds to it itself.
    static func stepped(_ value: Double, by step: Double?, in range: ClosedRange<Double>) -> Double {
        guard let step, step > 0 else { return value }
        let steps = ((value - range.lowerBound) / step).rounded()
        return min(max(range.lowerBound + steps * step, range.lowerBound), range.upperBound)
    }

    /// Takes off what binary arithmetic leaves behind, so that a slider moved back to the app's own default writes
    /// that number again: 0.3 and not 0.30000000000000004.
    static func rounded(_ value: Double) -> Double {
        (value * 1e10).rounded() / 1e10
    }
}
