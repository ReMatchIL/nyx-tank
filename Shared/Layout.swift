import CoreGraphics

/// Where everyone swims. Pure numbers, so the widget's picture and its motion agree.
struct Layout: Sendable {
    struct Member: Sendable {
        var c: Container
        var x: CGFloat, y: CGFloat, s: CGFloat
        var ink: Ink
        var striped: Bool { c.mb > 30 }
    }

    /// One fish, or a few small ones that move as one.
    struct Group: Identifiable, Sendable {
        var members: [Member]
        var w: CGFloat, h: CGFloat
        var isWhale = false
        /// Someone of this school is on the hook. The others stay where they were.
        var missesOne = false
        /// The path is an oval around `cx, cy`, `X` wide and `Y` high to each side, once around in `period` seconds.
        var cx: CGFloat = 0, cy: CGFloat = 0, X: CGFloat = 0, Y: CGFloat = 0
        var period: Double = 30, phase: Double = 0
        var id: String { members[0].c.name }
    }

    let size: CGSize
    /// How big a fish is drawn: 1 is a fish of 6 to 20 points to each side.
    let k: CGFloat
    let top: CGFloat, floor: CGFloat
    let groups: [Group]

    static func length(_ mb: Double, _ k: CGFloat) -> CGFloat { (6 + 5.4 * CGFloat(log10(mb + 1))) * k }

    init(_ tank: Tank, size: CGSize) {
        let W = size.width, H = size.height, unit = W / (W < 250 ? 170 : 364)
        let tiny = W < 250, low = H < 250
        let k: CGFloat = unit * (tiny ? 0.56 : low ? 0.62 : H < W * 1.3 ? 0.95 : 1.16)
        let top: CGFloat = 26 * min(1, max(0.75, k)), floor: CGFloat = low ? 20 : 30
        self.k = k; self.top = top; self.floor = floor; self.size = size
        let whale = tank.whale

        // Bigger ones swim alone, small ones in fours with their family.
        func member(_ c: Container) -> Member { Member(c: c, x: 0, y: 0, s: c == whale ? 50 * k : Self.length(c.mb, k), ink: .of(c)) }
        var alone = tank.running.filter { $0 == whale || $0.mb >= 12 }.map { c -> Group in
            let m = member(c)
            return Group(members: [m], w: m.s * 3.2, h: m.s * (c == whale ? 1.5 : 2.1), isWhale: c == whale)
        }
        let small = tank.running.filter { $0 != whale && $0.mb < 12 }
            .sorted { $0.family == $1.family ? $0.name < $1.name : $0.family < $1.family }
        var schools = stride(from: 0, to: small.count, by: 4).map { i -> Group in
            var list = small[i ..< min(i + 4, small.count)].map(member)
            var dice = Dice(Dice.seed(list[0].c.name))
            let spots: [(CGFloat, CGFloat)] = [(1.5, -0.2), (-1.2, -1.15), (-1.5, 1.05), (-4.1, 0.1)]
            let s = list.map(\.s).max() ?? 6
            for j in list.indices {
                let dx = (dice.next() - 0.5) * 0.7, dy = (dice.next() - 0.5) * 0.5
                list[j].x = (spots[j].0 + dx + (list.count > 1 ? 1.3 : -1.5)) * s
                list[j].y = (spots[j].1 + dy) * s
            }
            // Wide enough for the last one's tail, whichever way they look.
            return Group(members: list, w: s * (list.count > 1 ? 9.6 : 3.9), h: s * 4.9)
        }
        if tiny { alone = Array(alone.prefix(9)); schools = Array(schools.prefix(2)) }
        else if low { alone = Array(alone.prefix(15)); schools = Array(schools.prefix(4)) }

        // One lane each, from the top down. Names decide, so a fish keeps its lane when its memory changes.
        var all = alone + schools
        let lanes = all.indices.filter { !all[$0].isWhale }.sorted { all[$0].id < all[$1].id }
        let order = lanes.indices.sorted { Self.golden($0) < Self.golden($1) }
        let lo = top + 6 * k, hi = H - floor - 16 * k
        for (row, j) in order.enumerated() {
            var g = all[lanes[j]], dice = Dice(Dice.seed(g.id) ^ 0x9E37)
            g.cy = lo + g.h / 4 + (hi - lo - g.h / 2) * (CGFloat(row) + 0.5) / CGFloat(max(1, order.count))
            let reach = max(4, W / 2 - g.w * 0.46)
            g.X = reach * (0.62 + 0.38 * dice.next())
            g.Y = (dice.next() < 0.5 ? -1 : 1) * (4 + 8 * dice.next()) * k
            // iOS turns the hands only 15 to 20 times a second. A slow fish makes steps too small to see.
            let speed = (g.members.count > 1 ? 10 : 7) + 6 * dice.next()
            g.period = max(18, Double(2 * .pi * g.X / speed))
            g.cx = W / 2 + (dice.next() - 0.5) * 2 * max(0, reach - g.X)
            g.phase = Double(row) * 2.39996 + Double(dice.next() - 0.5) * 0.8
            all[lanes[j]] = g
        }
        if let i = all.firstIndex(where: \.isWhale) {
            all[i].cx = W / 2; all[i].cy = lo + (hi - lo) * (low ? 0.46 : 0.38)
            all[i].X = max(4, W / 2 - all[i].w * 0.36); all[i].Y = 9 * k
            all[i].period = 74; all[i].phase = 2.2
        }
        groups = all
    }

    private static func golden(_ i: Int) -> CGFloat { (CGFloat(i) * 0.618_033_988_7 + 0.31).truncatingRemainder(dividingBy: 1) }
}
