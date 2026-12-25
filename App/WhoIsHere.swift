import SwiftUI

/// Everyone in the tank by size, biggest first.
struct WhoIsHere: View {
    let tank: Tank
    /// When the server last answered.
    let heard: Date?
    @Environment(\.dismiss) private var dismiss

    private var total: Double { max(1, tank.running.reduce(0) { $0 + $1.mb }) }

    var body: some View {
        NavigationStack {
            List {
                if !tank.crashed.isEmpty { Section("Belly-up") { ForEach(tank.crashed) { row($0) } } }
                Section("\(tank.running.count) swimming") { ForEach(tank.running) { row($0) } }
                if !tank.asleep.isEmpty { Section("\(tank.asleep.count) asleep") { ForEach(tank.asleep) { row($0) } } }
                if let when { Section {} footer: { Text(when) } }
            }
            .navigationTitle("Who's in the tank")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }

    private var when: String? {
        if let heard, Date.now.timeIntervalSince(heard) < 20 { return "Live from the server" }
        return tank.at.map { "As it was on \($0.formatted(date: .abbreviated, time: .shortened))" }
    }

    private func row(_ c: Container) -> some View {
        HStack(spacing: 12) {
            Image(uiImage: portrait(c)).frame(width: 52, height: 30)
            Text(c.name).lineLimit(1)
            Spacer(minLength: 8)
            if c.state == .running {
                VStack(alignment: .trailing, spacing: 3) {
                    Text(c.size).monospacedDigit().foregroundStyle(.secondary)
                    Capsule().fill(Ink.of(c).color).frame(width: max(2, 90 * CGFloat(c.mb / total)), height: 3)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func portrait(_ c: Container) -> UIImage {
        Art.picture(52, 30) { g in
            if c == tank.whale { Art.whaleTail(g, 18); Art.whaleBody(g, 18); return }
            let s: CGFloat = c.state == .running ? min(14, Layout.length(c.mb, 0.72)) : 10
            let ink = c.state == .running ? Ink.of(c) : Art.sleeping
            if c.state == .crashed { g.scaleBy(x: 1, y: -1) }
            Art.fishTail(g, s, ink)
            Art.fishBody(g, s, ink, striped: c.mb > 30, awake: c.state == .running)
        }
    }
}
