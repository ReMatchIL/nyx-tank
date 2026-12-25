import UIKit

/// Every creature is drawn by code, facing right, with the middle of its body at 0,0.
enum Art {
    static func picture(_ w: CGFloat, _ h: CGFloat, scale: CGFloat = 3, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: max(1, w), height: max(1, h)), format: format).image {
            $0.cgContext.translateBy(x: max(1, w) / 2, y: max(1, h) / 2)
            draw($0.cgContext)
        }
    }

    // MARK: Fish

    static func fishTail(_ g: CGContext, _ s: CGFloat, _ ink: Ink) {
        let p = Pen(s)
        p.move(-0.7, 0); p.quad(-1.05, -0.18, -1.52, -0.62); p.quad(-1.2, 0, -1.52, 0.62); p.quad(-1.05, 0.18, -0.7, 0)
        g.fill(ink.mixed(.deep, 0.28), p.path)
    }

    static func fishBody(_ g: CGContext, _ s: CGFloat, _ ink: Ink, striped: Bool, awake: Bool = true) {
        let dark = ink.mixed(.deep, 0.28), light = ink.mixed(.white, 0.42)
        let back = Pen(s)
        back.move(0.3, -0.45); back.quad(-0.1, -0.98, -0.56, -0.8); back.quad(-0.42, -0.5, -0.5, -0.3)
        g.fill(dark, back.path)

        let body = Pen(s)
        body.move(1, 0.03); body.curve(0.66, -0.76, -0.42, -0.7, -0.92, -0.04); body.curve(-0.42, 0.66, 0.62, 0.74, 1, 0.03)
        g.fill(ink, body.path)
        g.inside(body.path) {
            g.oval(0.1 * s, 0.62 * s, 1.05 * s, 0.46 * s, light)
            guard striped else { return }
            for x in [0.2, -0.32] as [CGFloat] {
                let stripe = Pen(s)
                stripe.move(x, -1); stripe.quad(x + 0.16, 0, x, 1)
                g.stroke(Ink.white.alpha(0.55), 0.15 * s, stripe.path)
            }
        }

        let fin = Pen(s)
        fin.move(0.12, 0.1); fin.quad(-0.3, 0.1, -0.42, 0.46); fin.quad(-0.02, 0.5, 0.12, 0.1)
        g.fill(dark, fin.path)

        let e = max(1.5, 0.18 * s)
        if awake {
            g.oval(0.56 * s, -0.14 * s, e, e, .white)
            g.oval(0.56 * s + e * 0.28, -0.14 * s, e * 0.55, e * 0.55, .pupil)
        } else {
            let lid = CGMutablePath()
            lid.addArc(center: CGPoint(x: 0.56 * s, y: -0.2 * s), radius: e * 0.9, startAngle: 0.2 * .pi, endAngle: 0.8 * .pi, clockwise: false)
            g.stroke(Ink(0x2F3A48), 1.2, lid)
        }
    }

    static let sleeping = Ink(0xA9AFB8)

    // MARK: Whale

    static func whaleTail(_ g: CGContext, _ s: CGFloat) {
        let p = Pen(s)
        p.move(-0.7, -0.08); p.quad(-1.02, -0.12, -1.34, -0.42); p.quad(-1.3, -0.12, -1.12, 0)
        p.quad(-1.32, 0.1, -1.38, 0.34); p.quad(-1, 0.22, -0.7, 0.16)
        g.fill(Ink(0x6FA9E2), p.path)
    }

    static func whaleBody(_ g: CGContext, _ s: CGFloat) {
        let body = Pen(s)
        body.move(1, 0.02); body.curve(0.98, -0.62, -0.3, -0.66, -1.04, -0.03); body.curve(-0.5, 0.56, 0.86, 0.62, 1, 0.02)
        g.fill(Ink(0x85B7EB), body.path)
        g.inside(body.path) {
            let belly = Pen(s)
            belly.move(1.1, 0.06); belly.quad(0.2, 0.2, -0.9, 0.12); belly.line(-0.9, 1); belly.line(1.1, 1)
            g.fill(Ink(0xE6F1FB), belly.path)
            for i in 0 ..< 6 {
                let x = 0.72 - CGFloat(i) * 0.15, line = Pen(s)
                line.move(x, 0.2); line.quad(x - 0.06, 0.34, x - 0.16, 0.5)
                g.stroke(Ink(0x378ADD, 0.38), 1, line.path)
            }
        }
        let fin = Pen(s)
        fin.move(0.22, 0.18); fin.quad(-0.06, 0.3, -0.2, 0.62); fin.quad(0.12, 0.56, 0.4, 0.2)
        g.fill(Ink(0x378ADD), fin.path)
        g.oval(0.66 * s, -0.04 * s, 0.062 * s, 0.062 * s, .pupil)
        g.oval(0.675 * s, -0.06 * s, 0.02 * s, 0.02 * s, .white)
        let smile = Pen(s)
        smile.move(0.97, 0.1); smile.quad(0.84, 0.16, 0.74, 0.1)
        g.stroke(Ink(0x378ADD), max(0.9, 0.028 * s), smile.path)
    }

    // MARK: The bottom of the tank

    /// Three blades that grow out of the middle of the lower edge.
    static func plant(_ g: CGContext, _ h: CGFloat, _ a: Ink, _ b: Ink, seed: UInt32) {
        var dice = Dice(seed)
        for i in 0 ..< 3 {
            let x = CGFloat(i - 1) * 6, tall = h * (0.62 + 0.38 * dice.next()), bend = (dice.next() - 0.5) * 16
            let w = 4 + dice.next() * 2, y = h / 2, p = Pen()
            p.move(x - w / 2, y)
            p.curve(x - w / 2 + bend, y - tall * 0.4, x - w / 2 - bend, y - tall * 0.7, x + bend * 0.5, y - tall)
            p.curve(x + w / 2 - bend + 2, y - tall * 0.66, x + w / 2 + bend + 1, y - tall * 0.36, x + w / 2, y)
            g.fill(i % 2 == 0 ? b : a, p.path)
        }
    }

    /// Other tanks have a castle. This one has a little server.
    static func server(_ g: CGContext) {
        g.box(-19, -23, 38, 50, 5, Ink(0x2B3646))
        for x in [-15.5, 1.5] as [CGFloat] {
            g.box(x, -17, 14, 33, 2.5, Ink(0x3A485C))
            for i in 0 ..< 4 { g.box(x + 3, -13 + CGFloat(i) * 3, 8, 1.2, 0.4, Ink(0x56677F)) }
        }
        g.oval(-12, -23, 9, 3, Ink(0x1D9E75))
        g.oval(-19, -10, 2.5, 6, Ink(0x1D9E75))
    }

    static func crab(_ g: CGContext) {
        for q in [-1, 1] as [CGFloat] {
            for k in [0, 5, 10] as [CGFloat] {
                let leg = Pen()
                leg.move(q * 12, 2); leg.quad(q * (19 + k * 0.4), -1 + k * 0.5, q * (22 + k * 0.4), 4 + k)
                g.stroke(Ink(0x993C1D), 2.5, leg.path)
            }
            let arm = Pen()
            arm.move(q * 14, -3); arm.line(q * 21, -8)
            g.stroke(Ink(0xD85A30), 3, arm.path)
            // The claw is a round shape with a wedge missing at the top.
            let claw = Pen(), up: CGFloat = q > 0 ? -0.46 : -0.54
            claw.move(q * 23, -12)
            claw.path.addArc(center: CGPoint(x: q * 23, y: -12), radius: 6.8, startAngle: (up + 0.12) * .pi, endAngle: (up + 1.88) * .pi, clockwise: false)
            claw.close()
            g.fill(Ink(0xD85A30), claw.path)
        }
        g.oval(0, 0, 17, 11, Ink(0xD85A30))
        g.oval(0, 3.4, 12, 5, Ink(0xE8764E))
        for q in [-5, 5] as [CGFloat] {
            g.oval(q, -12, 3.6, 3.6, .white)
            g.oval(q + 0.6, -12, 1.8, 1.8, .pupil)
        }
        let smile = Pen()
        smile.move(-4, 1); smile.quad(0, 4, 4, 1)
        g.stroke(Ink(0x7A2B12), 1.3, smile.path)
    }

    // MARK: Water

    static func bubbles(_ g: CGContext, seed: UInt32) {
        var dice = Dice(seed)
        for _ in 0 ..< 3 + Int(seed % 3) {
            let x = (dice.next() - 0.5) * 12, y = (dice.next() - 0.5) * 46
            bubble(g, x, y, 1.4 + dice.next() * 3.2)
        }
    }

    static func bubble(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        let ring = CGMutablePath()
        ring.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        g.stroke(Ink(0xE6F1FB, 0.6), 1, ring)
        g.oval(x - r * 0.35, y - r * 0.35, r * 0.24, r * 0.24, Ink.white.alpha(0.75))
    }

    /// A shaft of light, bright at the top, gone at the bottom. Its top is in the middle of the upper edge.
    static func beam(_ g: CGContext, _ w: CGFloat, _ h: CGFloat, _ ink: Ink) {
        let p = Pen()
        p.move(-w * 0.03, -h / 2); p.line(w * 0.03, -h / 2); p.line(w / 2, h / 2); p.line(-w / 2, h / 2); p.close()
        g.inside(p.path) { g.fade([(0, ink), (0.2, ink), (0.85, ink.alpha(0)), (1, ink.alpha(0))], from: -h / 2, to: h / 2) }
    }

    /// The water's top edge. What is above the line is air.
    static func surface(_ g: CGContext, _ w: CGFloat, _ h: CGFloat, _ ink: Ink) {
        let p = Pen()
        p.move(-w / 2, -h / 2)
        var x = -w / 2
        while x <= w / 2 { p.line(x, h / 2 - 6 + 2.6 * sin(x / 13) + 1.2 * sin(x / 29)); x += 3 }
        p.line(w / 2, -h / 2); p.close()
        g.fill(ink.alpha(0.9), p.path)
    }

    static func sand(_ g: CGContext, _ w: CGFloat, _ h: CGFloat, _ colors: (Ink, Ink)) {
        let p = Pen()
        p.move(-w / 2, h / 2)
        var x: CGFloat = 0
        while x <= w + 4 { p.line(x - w / 2, -h / 2 + 7 + 4 * sin(x / 30) + 2 * sin(x / 11 + 1)); x += 4 }
        p.line(w / 2 + 4, h / 2); p.close()
        g.inside(p.path) { g.fade([(0, colors.0), (1, colors.1)], from: -h / 2, to: h / 2) }
    }

    // MARK: Words

    static func font(_ size: CGFloat, _ weight: UIFont.Weight = .semibold) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        return base.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: size) } ?? base
    }

    static func words(_ text: String, _ font: UIFont, _ ink: Ink) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: UIColor(cgColor: ink.cg)])
    }

    static func zzz(_ k: CGFloat) -> UIImage {
        picture(22 * k, 26 * k) { _ in
            words("z", font(11 * k, .bold), Ink(0xE6F1FB, 0.9)).draw(at: CGPoint(x: -10 * k, y: -2 * k))
            words("z", font(15 * k, .bold), Ink(0xE6F1FB, 0.9)).draw(at: CGPoint(x: -2 * k, y: -15 * k))
        }
    }

    /// The crab's speech bubble. Its little tail points at `tail`, measured from the bubble's right edge.
    static func speech(_ text: String, maxWidth: CGFloat, tail: CGFloat, size: CGFloat) -> UIImage {
        var size = size, line = words(text, font(size), .deep)
        while line.size().width + 24 > maxWidth, size > 8 { size -= 0.5; line = words(text, font(size), .deep) }
        let w = ceil(line.size().width) + 24, h = ceil(line.size().height) + 13
        return picture(w, h + 10) { g in
            g.box(-w / 2, -(h + 10) / 2, w, h, min(13, h / 2), .white)
            let p = Pen(), x = w / 2 - tail, y = h / 2 - 5
            p.move(x - 8, y - 1); p.line(x + 6, y - 1); p.line(x, y + 9); p.close()
            g.fill(.white, p.path)
            line.draw(at: CGPoint(x: -line.size().width / 2, y: -(h + 10) / 2 + (h - line.size().height) / 2))
        }
    }
}

/// A path in units of `s`.
struct Pen {
    let path = CGMutablePath()
    let s: CGFloat
    init(_ s: CGFloat = 1) { self.s = s }

    private func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * s, y: y * s) }
    func move(_ x: CGFloat, _ y: CGFloat) { path.move(to: at(x, y)) }
    func line(_ x: CGFloat, _ y: CGFloat) { path.addLine(to: at(x, y)) }
    func quad(_ cx: CGFloat, _ cy: CGFloat, _ x: CGFloat, _ y: CGFloat) { path.addQuadCurve(to: at(x, y), control: at(cx, cy)) }
    func curve(_ ax: CGFloat, _ ay: CGFloat, _ bx: CGFloat, _ by: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        path.addCurve(to: at(x, y), control1: at(ax, ay), control2: at(bx, by))
    }
    func close() { path.closeSubpath() }
}

extension CGContext {
    func fill(_ ink: Ink, _ path: CGPath) { setFillColor(ink.cg); addPath(path); fillPath() }

    func stroke(_ ink: Ink, _ width: CGFloat, _ path: CGPath) {
        setStrokeColor(ink.cg); setLineWidth(width); setLineCap(.round); addPath(path); strokePath()
    }

    func oval(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ ink: Ink) {
        setFillColor(ink.cg)
        fillEllipse(in: CGRect(x: x - a, y: y - b, width: a * 2, height: b * 2))
    }

    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ ink: Ink) {
        fill(ink, CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil))
    }

    func inside(_ path: CGPath, _ work: () -> Void) { saveGState(); addPath(path); clip(); work(); restoreGState() }

    func fade(_ stops: [(CGFloat, Ink)], from: CGFloat, to: CGFloat) {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let gradient = CGGradient(colorsSpace: space, colors: stops.map { $0.1.cg } as CFArray, locations: stops.map { $0.0 }) else { return }
        drawLinearGradient(gradient, start: CGPoint(x: 0, y: from), end: CGPoint(x: 0, y: to), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}
