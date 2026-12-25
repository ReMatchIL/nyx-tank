import AppIntents
import SwiftUI

/// The hook and whoever hangs on it. In front of the fish, behind the sand.
struct FishingLine: View {
    let kit: Kit
    let game: Game

    private var W: CGFloat { kit.size.width }
    private var H: CGFloat { kit.size.height }
    private var tiny: Bool { W < 250 }

    var body: some View {
        ZStack {
            switch game.line {
            case .waiting:
                hook.id(game.since).transition(.offset(y: -game.y - 30))
            case .caught(let fish):
                trophy(fish).id(game.since)
            case .missed(let excuse) where tiny:
                // The small one has no room for what the crab says.
                Pic(kit.note(excuse)).position(x: W / 2, y: kit.layout.top + 16).id(game.since).transition(.opacity)
            default:
                EmptyView()
            }
        }
        .frame(width: W, height: H)
        .animation(.spring(duration: 0.8, bounce: 0.25), value: game)
    }

    private func thread(_ x: CGFloat, to y: CGFloat) -> some View {
        Rectangle().fill(.white.opacity(0.75)).frame(width: 1.2, height: max(1, y)).position(x: x, y: y / 2)
    }

    private var hook: some View {
        ZStack {
            thread(game.x, to: game.y - 9)
            Pic(kit.hook).position(x: game.x, y: game.y)
        }
    }

    /// It comes from where the hook was and shows its best side.
    private func trophy(_ fish: Game.Fish) -> some View {
        let image = kit.trophy(fish), card = kit.card(fish)
        let gap: CGFloat = 6, all = image.size.height + gap + card.size.height
        let y = max(4, (H - all) / 2 - (tiny ? 0 : H * 0.06)) + image.size.height / 2
        return ZStack {
            ZStack {
                thread(W / 2, to: y - image.size.height * 0.32)
                Pic(image).position(x: W / 2, y: y)
            }
            .transition(.offset(x: game.x - W / 2, y: game.y - y).combined(with: .opacity))
            Pic(card).position(x: W / 2, y: y + image.size.height / 2 + gap + card.size.height / 2)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        }
    }
}

/// What a finger can do: the water is a net of invisible buttons, because a widget isn't told where it was touched.
/// The sand and the little server still open the app.
struct Touch: View {
    let kit: Kit
    let game: Game
    let family: String

    private var W: CGFloat { kit.size.width }
    private var H: CGFloat { kit.size.height }
    private var water: CGFloat { H - kit.layout.floor }

    var body: some View {
        ZStack {
            switch game.line {
            case .album:
                Button(intent: ShowAlbum(family, open: false)) { Pic(kit.album(Album.all)) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(kit.caught(Album.all)) of \(kit.tank.running.count) caught. Close")
                    .transition(.opacity)
            case .waiting:
                Button(intent: Reel(family, kit.size)) { glass(W, water) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Pull the hook up")
                    .position(x: W / 2, y: water / 2)
            default:
                net
                crab
            }
        }
        .frame(width: W, height: H)
        .animation(.easeOut(duration: 0.25), value: game.line == .album)
    }

    /// Not quite clear, so that it can be touched. Less than a hundredth counts as invisible, and iOS looks through it.
    private func glass(_ w: CGFloat, _ h: CGFloat) -> some View {
        Color.white.opacity(0.02).frame(width: w, height: h).contentShape(Rectangle())
    }

    private var net: some View {
        // Few, because every button makes the widget slower. The hook goes to the nearest lane anyway.
        let columns = W < 250 ? 3 : 4, rows = max(3, Int(water / 76))
        let w = W / CGFloat(columns), top = kit.layout.top * 0.5, h = (water - top) / CGFloat(rows)
        return ForEach(0 ..< columns * rows, id: \.self) { i in
            let x = (CGFloat(i % columns) + 0.5) * w, y = top + (CGFloat(i / columns) + 0.5) * h
            Button(intent: Cast(family, kit.size, x: x, y: y, reach: h)) { glass(w, h) }
                .buttonStyle(.plain)
                .accessibilityLabel("Drop the hook")
                .accessibilityHidden(i != columns * rows / 2)
                .position(x: x, y: y)
        }
    }

    private var crab: some View {
        let q = kit.crabScale
        // The crab itself, not glass in front of it.
        return Button(intent: ShowAlbum(family, open: true)) { Pic(kit.crab).padding(.bottom, 6 * q).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel("Show the album")
            .position(x: W - 44 * q, y: water + 1 + 3 * q)
    }
}

// MARK: Pictures

extension Kit {
    var hook: UIImage {
        once("hook") {
            Art.picture(18, 24) { g in
                let steel = Pen()
                steel.move(2, -11); steel.line(2, 4); steel.curve(2, 11, -7, 11, -7, 3)
                g.stroke(Ink(0xE6EDF5), 2, steel.path)
                let barb = Pen()
                barb.move(-7, 3); barb.line(-4, 5.5)
                g.stroke(Ink(0xE6EDF5), 1.6, barb.path)
                let worm = Pen()
                worm.move(-1, 9); worm.curve(-9, 9, -2, 2, -8, -2)
                g.stroke(Ink(0xF07F9B), 3.4, worm.path)
            }
        }
    }

    /// Big, nose up, on the line.
    func trophy(_ fish: Game.Fish) -> UIImage {
        let room = min(size.width, size.height), s = room * (fish.isWhale ? 0.24 : 0.17), side = s * 2.7
        return once("trophy \(fish.name)") {
            Art.picture(side * (fish.isWhale ? 1.1 : 0.8), side * (fish.isWhale ? 0.62 : 0.9), scale: 2) { g in
                g.rotate(by: fish.isWhale ? -0.16 : -1.05)
                g.translateBy(x: s * 0.2, y: 0)
                if fish.isWhale { Art.whaleTail(g, s); Art.whaleBody(g, s); return }
                let c = self.tank.running.first { $0.name == fish.name } ?? Container(name: fish.name, mb: 0, state: .running)
                Art.fishTail(g, s, .of(c)); Art.fishBody(g, s, .of(c), striped: c.mb > 30)
            }
        }
    }

    func card(_ fish: Game.Fish) -> UIImage {
        let news = fish.times == 1 ? "new!" : "caught \(fish.times) times"
        return once("card \(fish.name) \(fish.times)") {
            Art.label([(fish.name, 17), ("\(fish.size) · \(news)", 12)], maxWidth: self.size.width - 20)
        }
    }

    func note(_ text: String) -> UIImage { once("note \(text)") { Art.label([(text, 12)], maxWidth: self.size.width - 16) } }

    func caught(_ album: [String: Int]) -> Int { tank.running.filter { album[$0.name] != nil }.count }

    /// Everyone who can be caught. Who wasn't yet is only a shadow.
    func album(_ album: [String: Int]) -> UIImage {
        let W = size.width, H = size.height, fish = tank.running, done = caught(album)
        return once("album \(done)") {
            Art.picture(W, H, scale: 2) { g in
                g.box(-W / 2, -H / 2, W, H, 0, Ink(0x071A35, 0.94))
                let tiny = W < 250, head: CGFloat = tiny ? 30 : 38, edge: CGFloat = tiny ? 12 : 16
                let title = Art.words(done == fish.count && done > 0 ? "All \(done) caught!" : "\(done) of \(fish.count) caught", Art.font(tiny ? 13 : 16, .bold), .white)
                title.draw(at: CGPoint(x: -title.size().width / 2, y: -H / 2 + (tiny ? 10 : 13)))
                guard !fish.isEmpty else { return }
                let w = W - 2 * edge, h = H - head - edge
                // As many columns as make the tiles a bit wider than high.
                let columns = max(1, Int((CGFloat(fish.count) * w / (h * 1.5)).squareRoot().rounded(.up)))
                let rows = (fish.count + columns - 1) / columns, a = w / CGFloat(columns), b = h / CGFloat(rows), named = a > 50 && b > 32
                for (i, c) in fish.enumerated() {
                    let has = album[c.name] != nil, ink = has ? Ink.of(c) : Ink(0x1F3D66), whale = c == self.tank.whale
                    let room = min(a / 3.4, (named ? b - 13 : b) / 2), s = min(room, max(4, Layout.length(c.mb, 0.7)))
                    g.saveGState()
                    g.translateBy(x: -W / 2 + edge + (CGFloat(i % columns) + 0.5) * a, y: -H / 2 + head + (CGFloat(i / columns) + 0.5) * b)
                    g.saveGState()
                    g.translateBy(x: s * 0.2, y: named ? -6 : 0)
                    if has {
                        if whale { Art.whaleTail(g, s); Art.whaleBody(g, s) } else { Art.fishTail(g, s, ink); Art.fishBody(g, s, ink, striped: c.mb > 30) }
                    } else {
                        g.oval(0, 0, s, s * 0.5, ink)
                        let tail = Pen(s)
                        tail.move(-0.8, 0); tail.line(-1.45, -0.5); tail.line(-1.45, 0.5); tail.close()
                        g.fill(ink, tail.path)
                    }
                    g.restoreGState()
                    if named {
                        var name = has ? c.name : "?", text = Art.words(name, Art.font(9), .white)
                        while text.size().width > a - 4, name.count > 2 { name.removeLast(); text = Art.words(name + "…", Art.font(9), .white) }
                        text.draw(at: CGPoint(x: -text.size().width / 2, y: b / 2 - 13))
                    }
                    g.restoreGState()
                }
            }
        }
    }
}

extension Art {
    /// Lines of text on a white card.
    static func label(_ lines: [(String, CGFloat)], maxWidth: CGFloat) -> UIImage {
        let texts = lines.enumerated().map { i, line in
            var size = line.1, text = words(line.0, font(size, i == 0 ? .bold : .medium), .deep)
            while text.size().width + 24 > maxWidth, size > 7 { size -= 0.5; text = words(line.0, font(size, i == 0 ? .bold : .medium), .deep) }
            return text
        }
        let w = ceil(texts.map { $0.size().width }.max() ?? 0) + 24, h = ceil(texts.reduce(0) { $0 + $1.size().height }) + 12
        return picture(w, h) { g in
            g.box(-w / 2, -h / 2, w, h, min(13, h / 2), .white)
            var y = -h / 2 + 6
            for text in texts { text.draw(at: CGPoint(x: -text.size().width / 2, y: y)); y += text.size().height }
        }
    }
}
