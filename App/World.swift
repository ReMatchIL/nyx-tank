import SwiftUI

/// The living tank: a small simulation, stepped once for every frame on screen.
final class World {
    enum Fate {
        case stays
        /// Down to the sand: its container was stopped.
        case sleeps
        /// Up to the surface, belly first: its container crashed.
        case floats
        /// Out of the picture: its container is gone.
        case leaves
    }

    struct Fish {
        var c: Container
        /// Half its length now, and what it will be: whoever eats more grows.
        var s: CGFloat, goal: CGFloat
        var isWhale: Bool, ink: Ink, striped: Bool
        var body: Image, tail: Image, drawnAt: CGFloat
        var w: CGFloat { s * (isWhale ? 3 : 3.2) }
        var h: CGFloat { s * (isWhale ? 1.5 : 2.1) }
        var p = CGPoint.zero
        var v = CGVector.zero
        /// 1 looks right, -1 left. In between it is turning.
        var facing: CGFloat = 1
        var heading: CGFloat = 1
        var home: CGFloat = 0, cruise: CGFloat = 20, wag: CGFloat = 0, beat: CGFloat = 0
        /// Small ones keep their place beside this fish of their family.
        var leader: String?, place = CGPoint.zero
        var gulp: CGFloat = 0, fright: CGFloat = 0
        var fate = Fate.stays, goingTo = CGPoint.zero
        /// 1 is on its back.
        var roll: CGFloat = 0
        /// 1 is out of the simulation: the sleeper on the sand or the one at the surface has taken over.
        var gone: CGFloat = 0
        /// Still on its way in, so the glass doesn't hold it back.
        var entering = false
    }

    struct Flake { var p: CGPoint; var sway: CGFloat; var fall: CGFloat; var age: CGFloat = 0; var hunters: Set<Int> = [] }
    struct Bubble { var p: CGPoint; var r: CGFloat; var sway: CGFloat }

    private(set) var tank: Tank
    private(set) var fish: [Fish] = []
    private(set) var flakes: [Flake] = []
    private(set) var bubbles: [Bubble] = []
    private(set) var size = CGSize.zero
    private(set) var top: CGFloat = 60, ground: CGFloat = 700, k: CGFloat = 1.3
    private(set) var time: Double = 0
    private(set) var picked: String?
    /// What just happened. The crab says it for a while.
    private(set) var news: String?
    private var rim: CGFloat = 0
    private var pickedUntil: Double = 0, newsUntil: Double = 0
    private var last: Date?
    private var place: [String: Int] = [:]

    init(_ tank: Tank) { self.tank = tank }

    func who(_ name: String) -> Fish? { place[name].map { fish[$0] } }

    // MARK: Who swims where

    private struct Role {
        var c: Container, s: CGFloat, isWhale: Bool, ink: Ink, striped: Bool
        var start: CGPoint, home: CGFloat, heading: CGFloat, leader: String?, place: CGPoint
    }

    private func roles() -> [Role] {
        let layout = Layout(tank, size: CGSize(width: size.width, height: ground - rim + 30))
        return layout.groups.flatMap { g in
            g.members.map { m in
                let s = m.s * k / layout.k, h = s * (g.isWhale ? 1.5 : 2.1), boss = g.members[0]
                let x = g.cx + g.X * CGFloat(cos(g.phase)), y = min(max(g.cy + rim, top + h), ground - h)
                return Role(
                    c: m.c, s: s, isWhale: g.isWhale, ink: m.ink, striped: m.striped,
                    start: CGPoint(x: x + m.x, y: y + m.y), home: y, heading: sin(g.phase) > 0 ? -1 : 1,
                    leader: m.c == boss.c ? nil : boss.c.name,
                    place: CGPoint(x: (m.x - boss.x) * 1.2, y: (m.y - boss.y) * 1.2))
            }
        }
    }

    private func pictures(_ r: Role) -> (body: Image, tail: Image) {
        let s = r.s, w = s * (r.isWhale ? 3 : 3.2), h = s * (r.isWhale ? 1.5 : 2.1)
        return (Image(uiImage: Art.picture(w, h) { r.isWhale ? Art.whaleBody($0, s) : Art.fishBody($0, s, r.ink, striped: r.striped) }),
                Image(uiImage: Art.picture(w, h) { r.isWhale ? Art.whaleTail($0, s) : Art.fishTail($0, s, r.ink) }))
    }

    private func born(_ r: Role) -> Fish {
        let look = pictures(r)
        var f = Fish(c: r.c, s: r.s, goal: r.s, isWhale: r.isWhale, ink: r.ink, striped: r.striped, body: look.body, tail: look.tail, drawnAt: r.s)
        f.p = r.start; f.home = r.home
        f.heading = r.heading; f.facing = r.heading; f.beat = .random(in: 0 ... 6)
        f.cruise = r.isWhale ? 11 : 14 + 90 / (r.s + 4) + CGFloat.random(in: 0 ... 8)
        f.leader = r.leader; f.place = r.place
        return f
    }

    func fill(_ size: CGSize, top: CGFloat, bottom: CGFloat) {
        guard size.width > 50, size.height > 50, size != self.size else { return }
        self.size = size
        k = size.width / 364 * 1.24
        rim = top; self.top = top + 14; ground = size.height - bottom - 34 * k
        fish = roles().map(born)
        index()
        bubbles = (0 ..< 26).map { _ in Bubble(p: CGPoint(x: .random(in: 0 ... size.width), y: .random(in: self.top ... ground)), r: .random(in: 1.4 ... 5), sway: .random(in: 0 ... 6)) }
        last = nil
    }

    private func index() {
        place = Dictionary(fish.indices.map { (fish[$0].c.name, $0) }, uniquingKeysWith: { $1 })
        for j in flakes.indices { flakes[j].hunters = [] }
    }

    /// Where the sleepers lie and where the unlucky ones float.
    func bed(_ i: Int) -> CGPoint { CGPoint(x: (24 + CGFloat(min(i, 5)) * 27) * k * 0.95, y: ground + 3) }
    func shallows(_ i: Int) -> CGPoint { CGPoint(x: size.width * (0.24 + 0.17 * CGFloat(min(i, 4))), y: top + 13) }

    // MARK: News from the server

    /// Fish grow and shrink, new ones swim in, stopped ones go to sleep and crashed ones float up.
    func update(_ new: Tank) {
        let old = tank
        tank = new
        guard size.width > 0, new.all != old.all else { return }
        let wasAsleep = old.asleep.map(\.name), hadCrashed = old.crashed.map(\.name)
        let known = Set(old.all.map(\.name))
        var words: [String] = []

        for r in roles() {
            let name = r.c.name
            if let i = place[name] {
                var f = fish[i]
                let wasWhale = f.isWhale
                if r.isWhale != f.isWhale || r.striped != f.striped || abs(r.s / f.drawnAt - 1) > 0.05 {
                    let look = pictures(r)
                    (f.body, f.tail, f.drawnAt, f.isWhale, f.striped) = (look.body, look.tail, r.s, r.isWhale, r.striped)
                }
                // Everyone keeps their lane, so the tank stays calm. Only who left the school or became the whale finds a new one.
                if f.isWhale != wasWhale || (f.leader == nil) != (r.leader == nil) || f.fate != .stays { f.home = r.home }
                (f.c, f.goal, f.leader, f.place) = (r.c, r.s, r.leader, r.place)
                if f.fate != .stays { f.fate = .stays; f.gone = 0; words.append("\(name) is back") }
                fish[i] = f
                continue
            }
            var f = born(r)
            if let i = wasAsleep.firstIndex(of: name) {
                f.p = bed(i); f.p.y -= f.h * 0.3; words.append("\(name) woke up")
            } else if let i = hadCrashed.firstIndex(of: name) {
                f.p = shallows(i); f.roll = 1; words.append("\(name) is back")
            } else {
                f.p.x = f.heading > 0 ? -f.w : size.width + f.w; f.entering = true
                if !known.contains(name) { words.append("\(name) moved in") }
            }
            f.s = r.s * 0.5
            fish.append(f)
        }

        let swimming = Set(new.running.map(\.name)), beds = new.asleep.map(\.name), unlucky = new.crashed.map(\.name)
        for i in fish.indices where !swimming.contains(fish[i].c.name) {
            let name = fish[i].c.name
            if let j = beds.firstIndex(of: name) {
                if fish[i].fate != .sleeps { words.append("\(name) went to sleep") }
                fish[i].fate = .sleeps; fish[i].goingTo = bed(j)
            } else if let j = unlucky.firstIndex(of: name) {
                fish[i].fate = .floats; fish[i].goingTo = shallows(j)
            } else {
                if fish[i].fate != .leaves { words.append("\(name) moved out") }
                fish[i].fate = .leaves; fish[i].heading = fish[i].p.x > size.width / 2 ? 1 : -1
            }
            fish[i].leader = nil
        }
        index()
        // Someone crashed: then the crab's own line says it, for as long as it's true.
        if new.crashed.isEmpty, let first = words.first {
            news = words.count == 1 ? first : "\(first), and \(words.count - 1) more"
            newsUntil = time + 9
        }
    }

    // MARK: Fingers

    /// A tap on a fish says who it is. A tap on the water drops food.
    func tap(_ at: CGPoint) {
        let near = fish.indices.min { gap(fish[$0], at) < gap(fish[$1], at) }
        if let i = near, gap(fish[i], at) < 12 {
            picked = fish[i].c.name; pickedUntil = time + 4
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
        if time > newsUntil { news = nil }
        feed(dt)
        for i in fish.indices { fish[i].fate == .stays ? swim(i, dt) : go(i, dt) }
        let before = fish.count
        fish.removeAll { $0.gone >= 1 }
        if fish.count != before { index() }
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
                flakes.remove(at: j); f.gulp = 1
                bubbles.append(Bubble(p: CGPoint(x: f.p.x + f.facing * f.s, y: f.p.y - 2), r: .random(in: 1.5 ... 3), sway: t))
            }
        } else if let boss = f.leader.flatMap({ place[$0] }).map({ fish[$0] }), boss.fate == .stays {
            let spot = CGPoint(x: boss.p.x + f.place.x * boss.facing, y: boss.p.y + f.place.y + sin(t * 1.3 + f.beat) * 2.5)
            want = CGVector(dx: boss.v.dx + (spot.x - f.p.x) * 1.4, dy: boss.v.dy + (spot.y - f.p.y) * 1.4)
            let fast = hypot(want.dx, want.dy); if fast > 95 { want.dx *= 95 / fast; want.dy *= 95 / fast }
            f.heading = boss.heading
        } else {
            if f.p.x > size.width - edge { f.heading = -1 } else if f.p.x < edge { f.heading = 1 }
            else if CGFloat.random(in: 0 ... 1) < dt / 22 { f.heading *= -1 }
            want.dx = f.heading * f.cruise * (f.entering ? 2.4 : 1)
        }
        if f.fright > 0 { f.fright -= dt; want.dx = f.facing * 190; grip = 7 }
        let climb: CGFloat = f.isWhale ? 40 : 70
        want.dy = min(climb, max(-climb, want.dy))

        move(&f, want, grip, dt)
        if f.entering {
            f.entering = f.p.x < f.s || f.p.x > size.width - f.s
        } else {
            f.p.x = min(max(f.p.x, f.s * 0.6), size.width - f.s * 0.6)
        }
        // From the surface or the sand it first has to find its lane.
        f.p.y = min(max(f.p.y, top + (f.roll > 0 ? 0 : f.h * 0.4)), ground - f.h * 0.3)
        f.roll = max(0, f.roll - dt * 0.9)
        fish[i] = f
    }

    /// Its last way, for now.
    private func go(_ i: Int, _ dt: CGFloat) {
        var f = fish[i]
        switch f.fate {
        case .stays: return
        case .leaves:
            move(&f, CGVector(dx: f.heading * 95, dy: 0), 2, dt)
            if f.p.x < -f.w || f.p.x > size.width + f.w { f.gone = 1 }
        case .sleeps, .floats:
            let floats = f.fate == .floats, end = CGPoint(x: f.goingTo.x, y: f.goingTo.y + (floats ? f.h * 0.1 : -f.h * 0.22))
            let to = CGVector(dx: end.x - f.p.x, dy: end.y - f.p.y), far = hypot(to.dx, to.dy)
            if floats { f.roll = min(1, f.roll + dt * 0.8) }
            // A crashed one drifts up and moves no fin.
            let speed = min(floats ? 62 : 70, far * 1.6)
            move(&f, CGVector(dx: to.dx / max(1, far) * speed, dy: to.dy / max(1, far) * speed), floats ? 1.2 : 2.4, dt, swims: !floats)
            if far < 14 { f.gone += dt * 1.4 }
        }
        fish[i] = f
    }

    private func move(_ f: inout Fish, _ want: CGVector, _ grip: CGFloat, _ dt: CGFloat, swims: Bool = true) {
        let e = min(1, dt * grip)
        f.v.dx += (want.dx - f.v.dx) * e; f.v.dy += (want.dy - f.v.dy) * e
        f.p.x += f.v.dx * dt; f.p.y += f.v.dy * dt
        f.s += (f.goal - f.s) * min(1, dt * 1.1)
        f.gulp = max(0, f.gulp - dt * 2.4)
        guard swims else { return }
        let look: CGFloat = f.v.dx > 4 ? 1 : f.v.dx < -4 ? -1 : (f.facing >= 0 ? 1 : -1)
        f.facing += (look - f.facing) * min(1, dt * (f.isWhale ? 3.2 : 8))
        f.wag += dt * (f.isWhale ? 1.9 : 4 + hypot(f.v.dx, f.v.dy) * 0.16)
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
            let hungry = fish.indices.filter { !busy.contains($0) && fish[$0].fate == .stays }
                .sorted { hypot(fish[$0].p.x - at.x, fish[$0].p.y - at.y) < hypot(fish[$1].p.x - at.x, fish[$1].p.y - at.y) }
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
