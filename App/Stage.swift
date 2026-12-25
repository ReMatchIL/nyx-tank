import SwiftUI

/// The pictures that don't belong to a fish, drawn once per light.
final class Props {
    let mood: Mood
    let water: Image, beam: Image, beamSize: CGSize, sand: Image, surface: Image
    let plants: [(Image, CGFloat)], server: Image, crab: Image, sleeper: Image, floater: Image, zzz: Image
    let size: CGSize, k: CGFloat, floor: CGFloat

    init(_ world: World, _ mood: Mood) {
        let W = world.size.width, H = world.size.height, z = world.k, deep = world.size.height - world.ground
        self.mood = mood; size = world.size; k = z; floor = deep
        water = Image(uiImage: Art.picture(4, H, scale: 1) { c in
            c.fade(zip(Mood.stops, mood.water).map { ($0, $1) }, from: -H / 2, to: H / 2)
        })
        let b = CGSize(width: H * 0.17, height: H * 1.35)
        beamSize = b
        beam = Image(uiImage: Art.picture(b.width, b.height, scale: 1) { Art.beam($0, b.width, b.height, mood.beam) })
        sand = Image(uiImage: Art.picture(W + 40, deep + 8) { Art.sand($0, W + 40, deep + 8, mood.sand) })
        surface = Image(uiImage: Art.picture(W * 1.5, 160, scale: 2) { Art.surface($0, W * 1.5, 160, mood.surface) })
        let heights: [CGFloat] = [104, 64, 50, 84, 118, 72]
        plants = heights.indices.map { i in
            let h = heights[i] * z, even = i % 2 == 0
            let image = Art.picture(44, h) {
                Art.plant($0, h, Ink(even ? 0x0F6E56 : 0x1D9E75), Ink(even ? 0x26B587 : 0x0F6E56), seed: 31 + UInt32(i) * 7)
            }
            return (Image(uiImage: image), h)
        }
        server = Image(uiImage: Art.picture(52 * z, 64 * z) { $0.scaleBy(x: z, y: z); Art.server($0) })
        crab = Image(uiImage: Art.picture(64 * z, 46 * z) { $0.scaleBy(x: z, y: z); $0.translateBy(x: 0, y: 3); Art.crab($0) })
        sleeper = Image(uiImage: Art.picture(40 * z, 24 * z) { c in
            Art.fishTail(c, 10 * z, Art.sleeping)
            Art.fishBody(c, 10 * z, Art.sleeping, striped: false, awake: false)
        })
        floater = Image(uiImage: Art.picture(66 * z, 40 * z) { c in
            c.scaleBy(x: 1, y: -1)
            Art.fishTail(c, 17 * z, Art.sleeping)
            Art.fishBody(c, 17 * z, Art.sleeping, striped: false, awake: false)
        })
        zzz = Image(uiImage: Art.zzz(z))
    }
}

/// Draws one moment of the world. `lean` is how far the phone is tilted, -1 to 1.
struct Stage {
    let world: World
    let props: Props
    let lean: CGFloat
    let line: String

    private var W: CGFloat { world.size.width }
    private var H: CGFloat { world.size.height }
    private var t: CGFloat { CGFloat(world.time) }
    private var k: CGFloat { world.k }

    func draw(_ g: GraphicsContext) {
        g.draw(props.water, in: CGRect(origin: .zero, size: world.size))
        beams(g)
        bottom(g)
        for f in world.fish where !f.isWhale { fish(g, f) }
        for f in world.fish where f.isWhale { fish(g, f) }
        flakes(g)
        for (i, c) in world.tank.crashed.prefix(5).enumerated() { bellyUp(g, i, there: arrived(c)) }
        bubbles(g)
        sand(g)
        surface(g)
        crab(g)
        tag(g)
    }

    /// 0 while the fish is still on its way there, 1 when it has arrived or was there all along.
    private func arrived(_ c: Container) -> Double { Double(world.who(c.name)?.gone ?? 1) }

    private func beams(_ g: GraphicsContext) {
        var g = g
        g.blendMode = .plusLighter
        g.translateBy(x: W * 0.56 + lean * 26, y: -H * 0.14)
        for i in 0 ..< 22 {
            let turn = Double(i) / 22 * 2 * .pi + sin(Double(i) * 2.7) * 0.08 + Double(t) * 2 * .pi / 190
            guard cos(turn) > 0.5 else { continue } // the others shine up into the air
            var c = g
            c.rotate(by: .radians(turn - Double(lean) * 0.1))
            let w = props.beamSize.width * (0.5 + 0.5 * CGFloat((i * 7) % 5) / 4)
            c.opacity = 0.75 + 0.25 * sin(Double(t) * 0.6 + Double(i) * 1.9)
            c.draw(props.beam, in: CGRect(x: -w / 2, y: 0, width: w, height: props.beamSize.height))
        }
    }

    private func bottom(_ g: GraphicsContext) {
        let spots: [CGFloat] = [0.05, 0.13, 0.3, 0.55, 0.95, 0.66]
        for (i, plant) in props.plants.enumerated() {
            // Blades bend with the water: the higher up, the further they go.
            let sway = sin(t * 0.8 + CGFloat(i) * 1.7) * 0.07 + lean * 0.12, h = plant.1
            var c = g
            c.concatenate(CGAffineTransform(a: 1, b: 0, c: -sway, d: 1, tx: W * spots[i] - lean * 6, ty: world.ground + 12))
            c.draw(plant.0, in: CGRect(x: -22, y: -h, width: 44, height: h))
        }
        var s = g
        s.translateBy(x: W * 0.4 - lean * 5, y: world.ground - 12 * k); s.rotate(by: .radians(-0.1))
        s.draw(props.server, at: .zero)
        let on = world.time.truncatingRemainder(dividingBy: 1.6) < 0.9, lamp = CGRect(x: 11 * k - 2, y: 9 * k - 2, width: 4, height: 4)
        if on { s.fill(Path(ellipseIn: lamp), with: .color(world.tank.crashed.isEmpty ? Ink(0x7CF5B9).color : Ink(0xFF6B5E).color)) }
    }

    private func fish(_ g: GraphicsContext, _ f: World.Fish) {
        var c = g
        if f.gone > 0 { c.opacity = Double(1 - f.gone) }
        c.translateBy(x: f.p.x - lean * (f.s * 0.35), y: f.p.y)
        let tilt = atan2(f.v.dy, max(18, abs(f.v.dx))) * 0.55 * (f.facing >= 0 ? 1 : -1) * (1 - f.roll), big = 1 + 0.16 * sin(f.gulp * .pi)
        c.rotate(by: .radians(Double(tilt)))
        // Turning is a scale from 1 through 0 to -1, as if it swam around.
        // So is rolling over on its back.
        func edge(_ x: CGFloat) -> CGFloat { abs(x) < 0.12 ? (x < 0 ? -0.12 : 0.12) : x }
        c.scaleBy(x: edge(f.facing) * big, y: edge(cos(f.roll * .pi)) * big)
        let rect = CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h)
        var tail = c
        if f.isWhale {
            // A whale's tail goes up and down.
            tail.translateBy(x: -0.7 * f.s, y: 0); tail.concatenate(CGAffineTransform(a: 1, b: sin(f.wag) * 0.22, c: 0, d: 1, tx: 0, ty: 0)); tail.translateBy(x: 0.7 * f.s, y: 0)
        } else {
            // A fish's tail goes to and fro, which from the side looks shorter and longer.
            tail.translateBy(x: -0.72 * f.s, y: 0); tail.scaleBy(x: 0.8 + 0.24 * sin(f.wag * 2), y: 1); tail.translateBy(x: 0.72 * f.s, y: 0)
        }
        tail.draw(f.tail, in: rect)
        c.draw(f.body, in: rect)
    }

    private func flakes(_ g: GraphicsContext) {
        for f in world.flakes {
            var c = g
            c.translateBy(x: f.p.x, y: f.p.y); c.rotate(by: .radians(Double(f.age) * 1.4 + Double(f.sway)))
            c.fill(Path(ellipseIn: CGRect(x: -3, y: -2, width: 6, height: 4)), with: .color(Ink(0xE8764E).color))
        }
    }

    private func bubbles(_ g: GraphicsContext) {
        for b in world.bubbles {
            let ring = CGRect(x: b.p.x - b.r - lean * b.r, y: b.p.y - b.r, width: b.r * 2, height: b.r * 2), q = b.r * 0.24
            g.stroke(Path(ellipseIn: ring), with: .color(Ink(0xE6F1FB, 0.6).color), lineWidth: 1)
            g.fill(Path(ellipseIn: CGRect(x: ring.midX - b.r * 0.35 - q, y: ring.midY - b.r * 0.35 - q, width: q * 2, height: q * 2)), with: .color(.white.opacity(0.75)))
        }
    }

    private func sand(_ g: GraphicsContext) {
        g.draw(props.sand, in: CGRect(x: -20 - lean * 8, y: world.ground - 8, width: W + 40, height: props.floor + 8))
        for (i, c) in world.tank.asleep.prefix(5).enumerated() {
            let bed = world.bed(i), x = bed.x - lean * 8, y = bed.y, up = (t * 0.22 + CGFloat(i) * 0.37).truncatingRemainder(dividingBy: 1)
            var z = g
            z.opacity = arrived(c)
            z.draw(props.sleeper, at: CGPoint(x: x, y: y + sin(t * 0.9 + CGFloat(i)) * 0.8))
            z.opacity *= Double(min(1, min(up * 5, (1 - up) * 2.2)))
            z.draw(props.zzz, at: CGPoint(x: x + (14 + sin(up * 7) * 2.5) * k, y: y - (12 + up * 26) * k))
        }
    }

    private func surface(_ g: GraphicsContext) {
        var c = g
        // The water stays level when the phone doesn't.
        c.translateBy(x: W / 2 + sin(t * 0.55) * 14, y: world.top); c.rotate(by: .radians(Double(lean) * 0.09 + sin(Double(t) * 0.9) * 0.004))
        c.draw(props.surface, in: CGRect(x: -W * 0.75, y: -154, width: W * 1.5, height: 160))
    }

    private func bellyUp(_ g: GraphicsContext, _ i: Int, there: Double) {
        var c = g
        let at = world.shallows(i)
        c.opacity = there
        c.translateBy(x: at.x + sin(t * 0.4 + CGFloat(i)) * 8, y: at.y + sin(t * 1.2 + CGFloat(i)) * 2)
        c.rotate(by: .radians(sin(Double(t) + Double(i)) * 0.06))
        c.draw(props.floater, at: .zero)
    }

    private func crab(_ g: GraphicsContext) {
        let walk = sin(t * 0.35) * 9, x = W - 48 * k + walk - lean * 9, y = world.ground + 4
        g.draw(props.crab, at: CGPoint(x: x, y: y - 1 - abs(sin(t * 5)) * abs(cos(t * 0.35)) * 1.6))
        say(g, world.news ?? line, tail: CGPoint(x: x, y: y - 20 * k), ink: .deep, paper: .white)
    }

    private func tag(_ g: GraphicsContext) {
        guard let f = world.picked.flatMap(world.who) else { return }
        say(g, "\(f.c.name) · \(f.c.size)", tail: CGPoint(x: f.p.x - lean * f.s * 0.35, y: f.p.y - f.s * (f.isWhale ? 0.52 : 0.9)), ink: .white, paper: Ink(0x042C53, 0.88))
    }

    /// A speech bubble whose tail ends at `tail`. It stays inside the glass.
    private func say(_ g: GraphicsContext, _ words: String, tail: CGPoint, ink: Ink, paper: Ink) {
        let text = g.resolve(Text(words).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(ink.color))
        let room = text.measure(in: CGSize(width: W - 60, height: 60)), w = room.width + 26, h = room.height + 14
        let x = min(max(tail.x - w / 2, 12), W - 12 - w), box = CGRect(x: x, y: tail.y - 10 - h, width: w, height: h)
        let tx = min(max(tail.x, x + 18), x + w - 18)
        var shape = Path(roundedRect: box, cornerRadius: min(15, h / 2), style: .continuous)
        shape.move(to: CGPoint(x: tx - 8, y: box.maxY - 1)); shape.addLine(to: CGPoint(x: tx + 8, y: box.maxY - 1)); shape.addLine(to: CGPoint(x: tx, y: box.maxY + 9)); shape.closeSubpath()
        g.fill(shape, with: .color(paper.color))
        g.draw(text, in: CGRect(x: box.minX + 13, y: box.minY + 7, width: room.width, height: room.height))
    }
}
