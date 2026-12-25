import SwiftUI

/// The living tank: a small simulation, stepped once for every frame on screen.
final class World {
    struct Fish {
        let c: Container
        let s: CGFloat
        let isWhale: Bool
        let body: Image, tail: Image, w: CGFloat, h: CGFloat
        var p = CGPoint.zero
        var v = CGVector.zero
        /// 1 looks right, -1 left. In between it is turning.
        var facing: CGFloat = 1
        var heading: CGFloat = 1
        var home: CGFloat = 0, cruise: CGFloat = 20, wag: CGFloat = 0, beat: CGFloat = 0
        /// Small ones keep their place beside this fish of their family.
        var leader: Int?, place = CGPoint.zero
        var gulp: CGFloat = 0, fright: CGFloat = 0
    }

    struct Flake { var p: CGPoint; var sway: CGFloat; var fall: CGFloat; var age: CGFloat = 0; var hunters: Set<Int> = [] }
    struct Bubble { var p: CGPoint; var r: CGFloat; var sway: CGFloat }

    let tank: Tank
    private(set) var fish: [Fish] = []
    private(set) var flakes: [Flake] = []
    private(set) var bubbles: [Bubble] = []
    private(set) var size = CGSize.zero
    private(set) var top: CGFloat = 60, ground: CGFloat = 700, k: CGFloat = 1.3
    private(set) var time: Double = 0
    private(set) var picked: Int?
    private var pickedUntil: Double = 0
    private var last: Date?
    private(set) var eaten = 0

    init(_ tank: Tank) { self.tank = tank }

    // MARK: Setting up

    func fill(_ size: CGSize, top: CGFloat, bottom: CGFloat) {
        guard size.width > 50, size.height > 50, size != self.size else { return }
        self.size = size
        k = size.width / 364 * 1.24
        self.top = top + 14; ground = size.height - bottom - 34 * k
        let layout = Layout(tank, size: CGSize(width: size.width, height: ground - top + 30))
        fish = []
        for g in layout.groups {
            for m in g.members {
                let s = m.s * k / layout.k, w = s * (g.isWhale ? 3 : 3.2), h = s * (g.isWhale ? 1.5 : 2.1), ink = m.ink, striped = m.striped
                var f = Fish(
                    c: m.c, s: s, isWhale: g.isWhale,
                    body: Image(uiImage: Art.picture(w, h) { g.isWhale ? Art.whaleBody($0, s) : Art.fishBody($0, s, ink, striped: striped) }),
                    tail: Image(uiImage: Art.picture(w, h) { g.isWhale ? Art.whaleTail($0, s) : Art.fishTail($0, s, ink) }),
                    w: w, h: h)
                let x = g.cx + g.X * CGFloat(cos(g.phase)), y = min(max(g.cy + top, self.top + h), ground - h)
                f.p = CGPoint(x: x + m.x, y: y + m.y); f.home = y
                f.cruise = g.isWhale ? 11 : 14 + 90 / (s + 4) + CGFloat.random(in: 0 ... 8)
                f.heading = sin(g.phase) > 0 ? -1 : 1; f.facing = f.heading; f.beat = .random(in: 0 ... 6)
                if g.members.count > 1, m.c != g.members[0].c {
                    f.leader = fish.lastIndex(where: { $0.c == g.members[0].c })
                    f.place = CGPoint(x: (m.x - g.members[0].x) * 1.2, y: (m.y - g.members[0].y) * 1.2)
                }
                fish.append(f)
            }
        }
        bubbles = (0 ..< 26).map { _ in Bubble(p: CGPoint(x: .random(in: 0 ... size.width), y: .random(in: self.top ... ground)), r: .random(in: 1.4 ... 5), sway: .random(in: 0 ... 6)) }
        last = nil
    }

    // MARK: Fingers

    /// A tap on a fish says who it is. A tap on the water drops food.
    func tap(_ at: CGPoint) {
        let near = fish.indices.min { gap(fish[$0], at) < gap(fish[$1], at) }
        if let i = near, gap(fish[i], at) < 12 {
            picked = i; pickedUntil = time + 4
            fish[i].fright = 0.7
        } else if at.y > top - 10, at.y < ground {
            for _ in 0 ..< 5 {
                flakes.append(Flake(p: CGPoint(x: at.x + CGFloat.random(in: -16 ... 16), y: at.y + CGFloat.random(in: -8 ... 8)), sway: .random(in: 0 ... 6), fall: .random(in: 14 ... 24)))
            }
            if flakes.count > 60 { flakes.removeFirst(flakes.count - 60) }
        }
    }

    private func gap(_ f: Fish, _ at: CGPoint) -> CGFloat {
        let dx = max(0, abs(f.p.x - at.x) - f.s), dy = max(0, abs(f.p.y - at.y) - f.s * 0.5)
        return hypot(dx, dy)
    }

    // MARK: One frame

    func step(to now: Date) {
        let dt = CGFloat(min(0.05, max(0, last.map { now.timeIntervalSince($0) } ?? 0)))
        last = now; time += Double(dt)
        guard dt > 0 else { return }
        if time > pickedUntil { picked = nil }
        feed(dt)
        for i in fish.indices { swim(i, dt) }
        rise(dt)
    }

    private func swim(_ i: Int, _ dt: CGFloat) {
        var f = fish[i]
        let t = CGFloat(time), edge = f.s * 1.3
        var want = CGVector(dx: f.heading * f.cruise, dy: (f.home + sin(t * 0.7 + f.beat) * 7 * k - f.p.y) * 0.8)
        var grip: CGFloat = 2.2

        if let j = flakes.indices.first(where: { flakes[$0].hunters.contains(i) }) {
            // Dinner.
            let to = CGVector(dx: flakes[j].p.x - f.p.x - f.facing * f.s * 0.6, dy: flakes[j].p.y - f.p.y), far = max(1, hypot(to.dx, to.dy))
            let speed: CGFloat = f.isWhale ? 46 : 105
            want = CGVector(dx: to.dx / far * speed, dy: to.dy / far * speed); grip = 4
            if hypot(flakes[j].p.x - f.p.x, flakes[j].p.y - f.p.y) < f.s + 5 {
                flakes.remove(at: j); f.gulp = 1; eaten += 1
                bubbles.append(Bubble(p: CGPoint(x: f.p.x + f.facing * f.s, y: f.p.y - 2), r: .random(in: 1.5 ... 3), sway: t))
            }
        } else if let l = f.leader {
            let boss = fish[l], spot = CGPoint(x: boss.p.x + f.place.x * boss.facing, y: boss.p.y + f.place.y + sin(t * 1.3 + f.beat) * 2.5)
            want = CGVector(dx: boss.v.dx + (spot.x - f.p.x) * 1.4, dy: boss.v.dy + (spot.y - f.p.y) * 1.4)
            let fast = hypot(want.dx, want.dy); if fast > 95 { want.dx *= 95 / fast; want.dy *= 95 / fast }
            f.heading = boss.heading
        } else {
            if f.p.x > size.width - edge { f.heading = -1 } else if f.p.x < edge { f.heading = 1 }
            else if CGFloat.random(in: 0 ... 1) < dt / 22 { f.heading *= -1 }
            want.dx = f.heading * f.cruise
        }
        if f.fright > 0 { f.fright -= dt; want.dx = f.facing * 190; grip = 7 }

        let e = min(1, dt * grip)
        f.v.dx += (want.dx - f.v.dx) * e; f.v.dy += (want.dy - f.v.dy) * e
        f.p.x += f.v.dx * dt; f.p.y += f.v.dy * dt
        f.p.x = min(max(f.p.x, f.s * 0.6), size.width - f.s * 0.6)
        f.p.y = min(max(f.p.y, top + f.h * 0.4), ground - f.h * 0.3)
        let look: CGFloat = f.v.dx > 4 ? 1 : f.v.dx < -4 ? -1 : (f.facing >= 0 ? 1 : -1)
        f.facing += (look - f.facing) * min(1, dt * (f.isWhale ? 3.2 : 8))
        f.wag += dt * (f.isWhale ? 1.9 : 4 + hypot(f.v.dx, f.v.dy) * 0.16)
        f.gulp = max(0, f.gulp - dt * 2.4)
        fish[i] = f
    }

    private func feed(_ dt: CGFloat) {
        for j in flakes.indices {
            flakes[j].age += dt
            if flakes[j].p.y < ground - 2 {
                flakes[j].p.y += flakes[j].fall * dt
                flakes[j].p.x += sin(CGFloat(time) * 2 + flakes[j].sway) * 9 * dt
            }
            guard flakes[j].hunters.isEmpty, flakes[j].age > 0.25 else { continue }
            let busy = flakes.reduce(into: Set<Int>()) { $0.formUnion($1.hunters) }, at = flakes[j].p
            let hungry = fish.indices.filter { !busy.contains($0) }.sorted { hypot(fish[$0].p.x - at.x, fish[$0].p.y - at.y) < hypot(fish[$1].p.x - at.x, fish[$1].p.y - at.y) }
            flakes[j].hunters = Set(hungry.prefix(2))
        }
        flakes.removeAll { $0.age > 25 }
    }

    private func rise(_ dt: CGFloat) {
        for b in bubbles.indices {
            bubbles[b].p.y -= (13 + bubbles[b].r * 4) * dt
            bubbles[b].p.x += sin(CGFloat(time) * 1.6 + bubbles[b].sway) * 6 * dt
        }
        bubbles.removeAll { $0.p.y < top }
        while bubbles.count < 26 {
            let fromServer = Bool.random()
            bubbles.append(Bubble(p: CGPoint(x: fromServer ? size.width * 0.4 + CGFloat.random(in: -8 ... 8) : CGFloat.random(in: 0 ... size.width), y: ground - CGFloat.random(in: 0 ... 30)), r: .random(in: 1.4 ... 5), sway: .random(in: 0 ... 6)))
        }
    }
}
