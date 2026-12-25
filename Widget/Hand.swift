import SwiftUI

// iOS lets a widget move by itself in exactly one way: turning like a clock hand, at a constant speed.
// Everything that swims here is made of such turns, hung on each other.

extension View {
    /// Turns around its own middle, once around in `seconds`. A minus turns it the other way, seen in a mirror.
    @ViewBuilder
    func hand(_ seconds: Double) -> some View {
        if seconds >= 0 {
            clockHandRotationEffect(period: .custom(seconds))
        } else {
            scaleEffect(x: -1, y: 1).clockHandRotationEffect(period: .custom(-seconds)).scaleEffect(x: -1, y: 1)
        }
    }

    /// Two turns against each other give an oval instead of a circle: `X` to each side, `Y` up and down.
    /// The third turn keeps the fish upright. With `Y` = 0 it is a straight line, there and back.
    func swims(_ X: CGFloat, _ Y: CGFloat, every period: Double, phase: Double = 0) -> some View {
        self
            .rotationEffect(.radians(phase)).hand(period)
            .offset(x: (X - Y) / 2)
            .rotationEffect(.radians(-2 * phase)).hand(-period / 2)
            .offset(x: (X + Y) / 2)
            .rotationEffect(.radians(phase)).hand(period)
    }
}

/// Shows `right` while the oval above goes right, and `left` on its way back.
///
/// Each side is seen through half a plane that turns around a point far below. When its edge comes by, the fish has turned.
struct Turning<Right: View, Left: View>: View {
    let w: CGFloat, h: CGFloat
    let period: Double, phase: Double
    var masked = true
    @ViewBuilder let right: Right
    @ViewBuilder let left: Left

    var body: some View {
        ZStack {
            if masked {
                right.frame(width: w, height: h).mask { half(1) }
                left.frame(width: w, height: h).mask { half(-1) }
            } else {
                right.frame(width: w, height: h)
            }
        }
        .frame(width: w, height: h)
    }

    private func half(_ side: CGFloat) -> some View {
        // Far enough that the edge crosses the fish in about a tenth of a second.
        let far = min(20_000, max(900, 1.6 * w * CGFloat(period))), reach = far + w
        return Color.black
            .frame(width: reach, height: reach * 2)
            .offset(x: side * reach / 2)
            .rotationEffect(.radians(phase)).hand(period)
            .offset(y: far)
    }
}
