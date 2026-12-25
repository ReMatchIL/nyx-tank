import SwiftUI

/// The colors say whose turn it is before you read a word.
struct Paint {
    let ground, ink, wood, asleep: Color

    init(_ project: Project, at date: Date) {
        switch project.turn?.side {
        case .you where (project.flagFalls ?? .distantFuture) <= date:
            (ground, ink, wood, asleep) = (Color(hex: 0xB81420), .white, Color(hex: 0x3A0408), Color(hex: 0x8C5559))
        case .you:
            (ground, ink, wood, asleep) = (Color(hex: 0xFF6A3D), Color(hex: 0x260D04), Color(hex: 0x260D04), Color(hex: 0x8A5542))
        case .claude:
            (ground, ink, wood, asleep) = (Color(hex: 0x1C43B8), .white, Color(hex: 0x071A52), Color(hex: 0x5B6FAE))
        case nil:
            (ground, ink, wood, asleep) = (Color(hex: 0xF3F1EA), Color(hex: 0x23262A), Color(hex: 0x33383D), Color(hex: 0x8D9499))
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
}

/// A chess clock: two faces, and only the side whose turn it is runs.
struct ChessClock: View {
    let project: Project
    let date: Date
    let paint: Paint
    let width: CGFloat

    private var k: CGFloat { width / 240 }
    private let red = Color(hex: 0xE0202B), black = Color(hex: 0x1B1D20)

    var body: some View {
        ZStack {
            button(.you).position(x: 65 * k, y: 25 * k)
            button(.claude).position(x: 175 * k, y: 25 * k)
            RoundedRectangle(cornerRadius: 22 * k, style: .continuous).fill(paint.wood)
                .frame(width: 236 * k, height: 120 * k).position(x: 120 * k, y: 90 * k)
            face(.you).position(x: 65 * k, y: 82 * k)
            face(.claude).position(x: 175 * k, y: 82 * k)
            label(.you).position(x: 65 * k, y: 137 * k)
            label(.claude).position(x: 175 * k, y: 137 * k)
        }
        .frame(width: width, height: 150 * k)
        .accessibilityHidden(true)
    }

    private func runs(_ side: Side) -> Bool { project.turn?.side == side }

    /// Whoever made a move pressed their button down. The one who has to move has it up.
    private func button(_ side: Side) -> some View {
        RoundedRectangle(cornerRadius: 7 * k, style: .continuous).fill(paint.wood)
            .frame(width: 40 * k, height: 34 * k)
            .offset(y: (runs(side) ? 0 : project.turn == nil ? 8 : 14) * k)
            .animation(.bouncy(duration: 0.6, extraBounce: 0.2), value: project.turn)
    }

    private func label(_ side: Side) -> some View {
        Text(side == .you ? "You" : "Claude")
            .font(.system(size: 15 * k, weight: .semibold))
            .foregroundStyle(.white.opacity(runs(side) || project.turn == nil ? 1 : 0.72))
            .fixedSize()
    }

    private func face(_ side: Side) -> some View {
        let on = runs(side), ink = on ? black : paint.wood
        return ZStack {
            Circle().fill(on ? .white : paint.asleep)
            ForEach(0 ..< 12, id: \.self) { i in
                let big = i % 3 == 0
                Rectangle().fill(black).frame(width: (big ? 3 : 1.6) * k, height: (big ? 8 : 4) * k)
                    .offset(y: -(big ? 33 : 35) * k)
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            .opacity(on ? 1 : 0.45)
            if on, side == .you { flag }
            if on, let since = project.turn?.since {
                hand(ink, 5, up: 30, down: 6).turning(every: 3600, since: since)
                hand(red, 2, up: 36, down: 10).turning(every: 60, since: since)
            } else {
                hand(ink, 5, up: 30, down: 6)
            }
            Circle().fill(ink).frame(width: 9 * k)
        }
        .frame(width: 84 * k, height: 84 * k)
    }

    /// Points at 12. Its frame is the whole face, so that it turns around the middle.
    private func hand(_ color: Color, _ thick: CGFloat, up: CGFloat, down: CGFloat) -> some View {
        Capsule().fill(color)
            .frame(width: thick * k, height: (up + down + thick) * k)
            .offset(y: (down - up) / 2 * k)
            .frame(width: 84 * k, height: 84 * k)
    }

    /// Up for the first hour, then it falls.
    private var flag: some View {
        let down = (project.flagFalls ?? .distantFuture) <= date
        return Flag().fill(red).frame(width: 17 * k, height: 10 * k)
            .rotationEffect(.degrees(down ? 90 : 0), anchor: .leading)
            .offset(x: 8 * k, y: -20 * k)
            .animation(.bouncy(duration: 0.9, extraBounce: 0.3), value: down)
    }
}

private struct Flag: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: r.origin)
            p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX - r.width * 0.3, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

private extension View {
    /// Runs like a stopwatch that was at 12 at `since`. iOS turns a clock hand by the time of day,
    /// so the hand starts out turned back by where that hand stood at `since`. In GMT, or the time zone would shift it.
    func turning(every period: Double, since: Date) -> some View {
        let then = since.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        return rotationEffect(.degrees(-360 * then)).clockHandRotationEffect(period: .custom(period), in: .gmt)
    }
}
