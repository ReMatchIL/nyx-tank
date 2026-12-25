import SwiftUI
import UIKit

/// Written in the sand. The app and the widget each show their own, because after an update iOS can still run the old widget.
struct Version: View {
    static let text = "v" + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?")
    var size: CGFloat = 9

    var body: some View {
        Text(Self.text).font(.system(size: size, weight: .semibold, design: .rounded)).foregroundStyle(Ink(0x3A2A14, 0.7).color)
    }
}

struct Ink: Hashable, Sendable {
    var r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat

    init(r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat = 1) { (self.r, self.g, self.b, self.a) = (r, g, b, a) }

    init(_ hex: UInt32, _ a: CGFloat = 1) {
        self.init(r: CGFloat((hex >> 16) & 255) / 255, g: CGFloat((hex >> 8) & 255) / 255, b: CGFloat(hex & 255) / 255, a: a)
    }

    func mixed(_ other: Ink, _ k: CGFloat) -> Ink {
        Ink(r: r + (other.r - r) * k, g: g + (other.g - g) * k, b: b + (other.b - b) * k, a: a + (other.a - a) * k)
    }

    func alpha(_ a: CGFloat) -> Ink { Ink(r: r, g: g, b: b, a: a) }

    var cg: CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var color: Color { Color(.sRGB, red: Double(r), green: Double(g), blue: Double(b), opacity: Double(a)) }

    static let white = Ink(0xFFFFFF), deep = Ink(0x0C447C), pupil = Ink(0x042C53)

    /// Coral, amber, teal, pink, lavender, lime: one per family.
    static let families = [Ink(0xF0997B), Ink(0xFAC775), Ink(0x5DCAA5), Ink(0xED93B1), Ink(0xAFA9EC), Ink(0xC0DD97)]
    static func of(_ c: Container) -> Ink { families[Int(Dice.seed(c.family) % UInt32(families.count))] }
}

/// The light in the tank follows the hour.
enum Mood: String, CaseIterable, Sendable {
    case day, dusk, night

    init(hour: Int) {
        switch hour {
        case 7 ..< 16: self = .day
        case 6, 16 ..< 19: self = .dusk
        default: self = .night
        }
    }

    init(at date: Date) { self.init(hour: Calendar.current.component(.hour, from: date)) }

    /// Water from the surface down to the sand, at 0, 12, 50 and 100 %.
    var water: [Ink] {
        switch self {
        case .day: [Ink(0x6FBDF2), Ink(0x2E86D6), Ink(0x185FA5), Ink(0x0C447C)]
        case .dusk: [Ink(0xF2A07A), Ink(0xA8567E), Ink(0x3B3F86), Ink(0x1A2A5E)]
        case .night: [Ink(0x2C5C93), Ink(0x123A6B), Ink(0x0B274C), Ink(0x071A35)]
        }
    }

    static let stops: [CGFloat] = [0, 0.12, 0.5, 1]

    var beam: Ink {
        switch self {
        case .day: Ink(0xFFFFFF, 0.15)
        case .dusk: Ink(0xFFC48C, 0.19)
        case .night: Ink(0x96CDFF, 0.13)
        }
    }

    var sand: (Ink, Ink) {
        switch self {
        case .day: (Ink(0xFAD48F), Ink(0xE9B261))
        case .dusk: (Ink(0xE9B98C), Ink(0xB98468))
        case .night: (Ink(0x8B8FA0), Ink(0x5E657C))
        }
    }

    var surface: Ink {
        switch self {
        case .day: Ink(0xBFE3FB)
        case .dusk: Ink(0xFFD9B8)
        case .night: Ink(0x7FB2DE)
        }
    }
}
