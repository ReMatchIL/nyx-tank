import CoreGraphics

/// The same name always lands on the same color, lane and speed, in the app and in every widget.
struct Dice {
    private var state: UInt32
    init(_ seed: UInt32) { state = seed }

    mutating func next() -> CGFloat {
        state = state &* 1_664_525 &+ 1_013_904_223
        return CGFloat(state) / 4_294_967_296
    }

    static func seed(_ text: String) -> UInt32 {
        text.utf16.reduce(5381) { ($0 &* 33) ^ UInt32($1) }
    }
}
