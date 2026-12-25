import SwiftUI

struct TankScene: View {
    let kit: Kit
    let mood: Mood
    let line: String
    let game: Game
    let family: String
    var trial = Trial.all

    private var W: CGFloat { kit.size.width }
    private var H: CGFloat { kit.size.height }
    private var k: CGFloat { kit.k }
    private var ground: CGFloat { H - kit.layout.floor }
    private var tiny: Bool { W < 250 }
    /// Only the bigger ones move their tails. Every tail costs six more turns.
    private static let wagging = 6

    /// iOS asks for the placeholders of all sizes at once and stops a widget that is slow or big then. It covers
    /// them with grey boxes anyway, so they are only water and sand.
    var bare = false

    var body: some View {
        if bare {
            ZStack {
                Pic(kit.water(mood), w: W, h: H).position(x: W / 2, y: H / 2)
                Pic(kit.sand(mood)).position(x: W / 2, y: H - (kit.layout.floor + 7) / 2)
            }
            .frame(width: W, height: H)
            .clipped()
        } else {
            tank
        }
    }

    private var tank: some View {
        ZStack {
            Pic(kit.water(mood), w: W, h: H).position(x: W / 2, y: H / 2)
            if trial != .noLight, trial != .oneFish { beams }
            if trial != .noBubbles, trial != .oneFish { bubbles }
            if trial != .oneFish { plants }
            server
            if trial == .shoals {
                ForEach(0 ..< Self.shoals, id: \.self) { shoal($0) }
                ForEach(kit.layout.groups.filter(\.isWhale)) { school($0, wags: true) }
            } else {
                ForEach(trial == .oneFish ? Array(inOrder.suffix(1)) : inOrder, id: \.self) { i in
                    school(kit.layout.groups[i], wags: i < Self.wagging && trial != .noTails)
                }
            }
            ForEach(Array(kit.tank.crashed.prefix(3).enumerated()), id: \.offset) { i, _ in bellyUp(i) }
            FishingLine(kit: kit, game: game)
            Pic(kit.sand(mood)).position(x: W / 2, y: H - (kit.layout.floor + 7) / 2)
            ForEach(Array(kit.tank.asleep.prefix(tiny ? 3 : 4).enumerated()), id: \.offset) { i, _ in sleeper(i) }
            Text("test \(trial.rawValue): \(trial.name)").font(.system(size: 11, weight: .bold)).foregroundStyle(.black).position(x: W / 2, y: H - 10)
            Pic(kit.surface(mood)).swims(14, 1.5, every: 11).position(x: W / 2, y: kit.layout.top - 30)
            crab
        }
        .frame(width: W, height: H)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Fish tank: \(line)")
        // Without a family it is only a picture, for example in the gallery.
        .overlay { if !family.isEmpty { TrialTouch(size: kit.size, family: family, many: trial != .oneButton && trial != .oneFish) } }
    }

    /// The whale swims in front, so nobody hides its face.
    private var inOrder: [Int] {
        let g = kit.layout.groups
        return g.indices.filter { !g[$0].isWhale } + g.indices.filter { g[$0].isWhale }
    }

    /// Without the one on the hook. Nobody, if it swam alone.
    private func free(_ g: Layout.Group) -> Layout.Group? {
        guard case .caught(let fish) = game.line, g.members.contains(where: { $0.c.name == fish.name }) else { return g }
        guard g.members.count > 1 else { return nil }
        var rest = g
        rest.members.removeAll { $0.c.name == fish.name }
        rest.missesOne = true
        return rest
    }

    private func school(_ g: Layout.Group, wags: Bool) -> some View {
        Turning(w: g.w, h: g.h, period: g.period, phase: g.phase, masked: trial != .noTurning) {
            fish(g, right: true, wags: wags)
        } left: {
            fish(g, right: false, wags: wags)
        }
        .swims(g.X, g.Y, every: g.period, phase: g.phase)
        .position(x: g.cx, y: g.cy)
    }

    private static let shoals = 5

    /// A few lanes that move as one, so they share their turning.
    private func shoal(_ n: Int) -> some View {
        let all = kit.layout.groups.filter { !$0.isWhale }.sorted { $0.cy < $1.cy }
        let mine = all.indices.filter { $0 % Self.shoals == n }.map { all[$0] }
        let X = mine.map(\.X).min() ?? 10, period = 24 + 5 * Double(n), phase = Double(n) * 2.4
        return Turning(w: W, h: H, period: period, phase: phase) {
            ZStack { ForEach(mine) { g in fish(g, right: true, wags: false).position(x: g.cx, y: g.cy) } }
        } left: {
            ZStack { ForEach(mine) { g in fish(g, right: false, wags: false).position(x: g.cx, y: g.cy) } }
        }
        .swims(X, 6 * k, every: period, phase: phase)
        .position(x: W / 2, y: H / 2)
    }

    @ViewBuilder
    private func fish(_ g: Layout.Group, right: Bool, wags: Bool) -> some View {
        if wags {
            let s = g.members[0].s
            ZStack {
                if g.isWhale {
                    drawn(g, right, .tail).swims(0, 0.05 * s, every: 3.4, phase: g.phase)
                } else {
                    drawn(g, right, .tail).swims(0.1 * s, 0, every: 1.1 + Double(s) * 0.03, phase: g.phase)
                }
                drawn(g, right, .body)
            }
        } else {
            drawn(g, right, .all)
        }
    }

    /// A widget has to get by with 30 MB, so a fish that swims alone looks left in a mirror. In a school
    /// everyone keeps their place when they turn, and that takes a second picture.
    @ViewBuilder
    private func drawn(_ g: Layout.Group, _ right: Bool, _ part: Kit.Part) -> some View {
        if g.members.count == 1, !g.missesOne {
            let piece = kit.piece(g, part)
            Pic(piece.image).offset(x: piece.x, y: g.members[0].y).scaleEffect(x: right ? 1 : -1, y: 1)
        } else {
            Pic(kit.group(g, right: right, part))
        }
    }

    /// Shafts of light: a wheel that hangs above the water and takes three and a half minutes to turn.
    private var beams: some View {
        let image = kit.beam(mood), n = 26
        return ZStack {
            ForEach(0 ..< n, id: \.self) { i in
                Pic(image, w: image.size.width * (0.55 + 0.45 * CGFloat((i * 7) % 5) / 4))
                    .offset(y: image.size.height / 2)
                    .rotationEffect(.radians(Double(i) / Double(n) * 2 * .pi + sin(Double(i) * 2.7) * 0.08))
            }
        }
        .hand(210)
        .position(x: W * 0.56, y: -H * 0.22)
    }

    /// Bubbles sit on the rims of two huge wheels beside the tank, so inside of it they rise.
    private var bubbles: some View {
        let r = H * 1.5
        return ZStack {
            ForEach(0 ..< 2, id: \.self) { j in
                let side: CGFloat = j == 0 ? 1 : -1, n = max(6, Int(2 * .pi * r / (j == 0 ? 250 : 290)))
                ZStack {
                    ForEach(0 ..< n, id: \.self) { i in
                        Pic(kit.bubbles((i + j * 3) % 6))
                            .offset(x: -r)
                            .rotationEffect(.radians(Double(i) / Double(n) * 2 * .pi + Double((i * 37) % 11) / 90))
                    }
                }
                .hand(Double(side) * Double(r) * (j == 0 ? 0.38 : 0.3))
                .position(x: W * (j == 0 ? 0.2 : 0.8) + side * r, y: H / 2)
            }
        }
    }

    private var plants: some View {
        let spots: [(CGFloat, CGFloat)] = tiny ? [(0.06, 96), (0.36, 50), (0.94, 80)] : [(0.05, 104), (0.12, 64), (0.31, 50), (0.53, 84), (0.95, 118)]
        return ZStack {
            ForEach(spots.indices, id: \.self) { i in
                let h = spots[i].1 * k
                Pic(kit.plant(i, h))
                    .swims(3.5, 0.8, every: 7 + Double(i) * 1.3, phase: Double(i) * 2)
                    .position(x: W * spots[i].0, y: ground + 12 - h / 2)
            }
        }
    }

    private var server: some View {
        ZStack {
            Pic(kit.server)
            // Its lamp blinks: a turning half plane again, up close.
            Pic(kit.lamp)
                .mask { Color.black.frame(width: 60, height: 120).offset(x: 30).hand(2.4).offset(y: 40) }
                .offset(x: 11 * k, y: 9 * k)
        }
        .rotationEffect(.radians(-0.1))
        .position(x: W * (tiny ? 0.52 : 0.4), y: ground - 12 * k)
    }

    private func sleeper(_ i: Int) -> some View {
        let q = max(0.62, k * 0.9), x = 22 * q + CGFloat(i) * 27 * q, y = ground + 2
        return ZStack {
            Pic(kit.sleeper(q)).position(x: x, y: y)
            Pic(kit.zzz).swims(2.2, 1.6, every: 5 + Double(i), phase: Double(i)).position(x: x + 15 * q, y: y - 19 * q)
        }
    }

    private func bellyUp(_ i: Int) -> some View {
        Pic(kit.sleeper(k * 1.5, upsideDown: true))
            .swims(5, 2, every: 6 + Double(i), phase: Double(i) * 2)
            .position(x: W * (0.3 + 0.2 * CGFloat(i)), y: kit.layout.top + 7)
    }

    private var crab: some View {
        let q = kit.crabScale, x = W - 44 * q, y = ground + 2
        let speech = kit.speech(line)
        return ZStack {
            // With the game on, the crab is a button and stands in Touch.
            if family.isEmpty || game.line == .waiting || game.line == .album { Pic(kit.crab).position(x: x, y: y - 1) }
            if !tiny {
                Pic(speech).position(x: W - 12 - speech.size.width / 2, y: y - 19 * q - speech.size.height / 2)
            }
        }
    }
}
