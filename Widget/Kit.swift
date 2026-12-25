import SwiftUI
import UIKit

/// The pictures for one widget size. Drawn when they are needed and shared by every entry of the timeline.
final class Kit: Sendable {
    let tank: Tank
    let layout: Layout
    var size: CGSize { layout.size }
    var k: CGFloat { layout.k }

    /// iOS stops a widget that takes more than 30 MB, and one process draws every size on the Home Screen.
    /// So all kits share one box of pictures. What doesn't fit any more is drawn again.
    private static let box: NSCache<NSString, UIImage> = {
        let box = NSCache<NSString, UIImage>()
        box.totalCostLimit = 7 << 20
        return box
    }()

    private let name: String

    static func of(_ tank: Tank, _ size: CGSize) -> Kit { Kit(tank, size) }

    private init(_ tank: Tank, _ size: CGSize) {
        self.tank = tank
        layout = Layout(tank, size: size)
        // The same fish at the same size are the same pictures.
        var hash = Hasher()
        hash.combine(tank.all); hash.combine(size.width); hash.combine(size.height)
        name = String(hash.finalize())
    }

    func once(_ key: String, _ make: () -> UIImage) -> UIImage {
        let key = "\(name) \(key)" as NSString
        if let image = Self.box.object(forKey: key) { return image }
        let image = autoreleasepool(invoking: make)
        Self.box.setObject(image, forKey: key, cost: image.cgImage.map { $0.bytesPerRow * $0.height } ?? 0)
        return image
    }

    enum Part: String { case all, tail, body }

    func group(_ g: Layout.Group, right: Bool, _ part: Part = .all) -> UIImage {
        once("\(g.members.map(\.c.name).joined(separator: ",")) \(right) \(part.rawValue)") {
            Art.picture(g.w, g.h) { c in
                for m in g.members {
                    c.saveGState()
                    c.translateBy(x: m.x, y: m.y)
                    if !right { c.scaleBy(x: -1, y: 1) }
                    if part != .body { g.isWhale ? Art.whaleTail(c, m.s) : Art.fishTail(c, m.s, m.ink) }
                    if part != .tail { g.isWhale ? Art.whaleBody(c, m.s) : Art.fishBody(c, m.s, m.ink, striped: m.striped) }
                    c.restoreGState()
                }
            }
        }
    }

    /// A fish that swims alone, cut close: only as wide as what is drawn. `x` is where the middle of the picture belongs.
    func piece(_ g: Layout.Group, _ part: Part) -> (image: UIImage, x: CGFloat) {
        let m = g.members[0], s = m.s
        let (from, to): (CGFloat, CGFloat) = switch part {
        case .all: (g.isWhale ? -1.42 : -1.56, 1.06)
        case .tail: (g.isWhale ? -1.42 : -1.56, -0.62)
        case .body: (-1.08, 1.06)
        }
        let middle = (from + to) / 2 * s
        let image = once("piece \(m.c.name) \(part.rawValue)") {
            Art.picture((to - from) * s, g.h) { c in
                c.translateBy(x: -middle, y: 0)
                if part != .body { g.isWhale ? Art.whaleTail(c, s) : Art.fishTail(c, s, m.ink) }
                if part != .tail { g.isWhale ? Art.whaleBody(c, s) : Art.fishBody(c, s, m.ink, striped: m.striped) }
            }
        }
        return (image, middle + m.x)
    }

    func water(_ mood: Mood) -> UIImage {
        once("water \(mood)") {
            Art.picture(4, size.height, scale: 1) { c in
                c.fade(zip(Mood.stops, mood.water).map { ($0, $1) }, from: -size.height / 2, to: size.height / 2)
            }
        }
    }

    func beam(_ mood: Mood) -> UIImage {
        let h = size.height * 1.5
        return once("beam \(mood)") { Art.picture(h * 0.13, h, scale: 1) { Art.beam($0, h * 0.13, h, mood.beam) } }
    }

    func sand(_ mood: Mood) -> UIImage {
        let w = size.width, h = layout.floor + 7
        return once("sand \(mood)") { Art.picture(w, h, scale: 2) { Art.sand($0, w, h, mood.sand) } }
    }

    func surface(_ mood: Mood) -> UIImage {
        let w = size.width * 1.6, h: CGFloat = 40
        return once("surface \(mood)") { Art.picture(w, h, scale: 2) { Art.surface($0, w, h, mood.surface) } }
    }

    func bubbles(_ i: Int) -> UIImage { once("bubbles \(i)") { Art.picture(24, 60) { Art.bubbles($0, seed: UInt32(i + 1) &* 977) } } }

    func plant(_ i: Int, _ h: CGFloat) -> UIImage {
        let a = i % 2 == 0 ? Ink(0x0F6E56) : Ink(0x1D9E75), b = i % 2 == 0 ? Ink(0x26B587) : Ink(0x0F6E56)
        return once("plant \(i)") { Art.picture(44, h) { Art.plant($0, h, a, b, seed: 31 + UInt32(i) * 7) } }
    }

    var server: UIImage { once("server") { Art.picture(52 * k, 64 * k) { $0.scaleBy(x: k, y: k); Art.server($0) } } }
    var lamp: UIImage { once("lamp") { Art.picture(6, 6) { $0.oval(0, 0, 1.7, 1.7, self.tank.crashed.isEmpty ? Ink(0x7CF5B9) : Ink(0xFF6B5E)) } } }
    var zzz: UIImage { once("zzz") { Art.zzz(k) } }

    var crabScale: CGFloat { max(0.7, min(1, k)) }
    var crab: UIImage {
        let q = crabScale
        return once("crab") { Art.picture(64 * q, 46 * q) { $0.scaleBy(x: q, y: q); $0.translateBy(x: 0, y: 3); Art.crab($0) } }
    }

    func sleeper(_ k: CGFloat, upsideDown: Bool = false) -> UIImage {
        once("sleeper \(upsideDown)") {
            Art.picture(40 * k, 24 * k) { c in
                if upsideDown { c.scaleBy(x: 1, y: -1) }
                Art.fishTail(c, 10 * k, Art.sleeping)
                Art.fishBody(c, 10 * k, Art.sleeping, striped: false, awake: false)
            }
        }
    }

    func speech(_ line: String) -> UIImage {
        once("speech \(line)") {
            Art.speech(line, maxWidth: size.width - 24, tail: 44 * crabScale - 12, size: 12.5 * max(0.86, crabScale))
        }
    }
}

/// A picture at its own size that keeps its colors on tinted and clear Home Screens.
struct Pic: View {
    let image: UIImage
    var w: CGFloat?, h: CGFloat?

    init(_ image: UIImage, w: CGFloat? = nil, h: CGFloat? = nil) { (self.image, self.w, self.h) = (image, w, h) }

    var body: some View {
        Image(uiImage: image).resizable().interpolation(.high).widgetAccentedRenderingMode(.fullColor)
            .frame(width: w ?? image.size.width, height: h ?? image.size.height)
    }
}
