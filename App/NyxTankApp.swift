import OSLog
import SwiftUI
import UIKit
import WidgetKit

/// How long things take. The check on the simulated iPhone reads it.
private let clock = Logger(subsystem: "com.yhirsh.nyxtank", category: "clock")

@main
struct NyxTankApp: App {
    var body: some Scene {
        WindowGroup { TankScreen().preferredColorScheme(.dark).statusBarHidden() }
    }
}

struct TankScreen: View {
    @State private var world = World(Feed.latest)
    @State private var tank = Feed.latest
    /// When the server last answered.
    @State private var heard: Date?
    @State private var shelf = Shelf()
    @State private var tilt = Tilt()
    /// No light picked means the light of the hour.
    @State private var light = Mood(rawValue: UserDefaults.standard.string(forKey: "lights") ?? "")
    @State private var line = 0
    @State private var showsList = false
    @Environment(\.scenePhase) private var phase

    /// Keeps the drawn props between frames.
    final class Shelf {
        private var props: Props?
        func props(_ world: World, _ mood: Mood) -> Props {
            if let props, props.mood == mood, props.size == world.size { return props }
            let began = Date.now, made = Props(world, mood)
            clock.notice("light drawn in \(Int(Date.now.timeIntervalSince(began) * 1000)) ms")
            props = made
            return made
        }
    }

    var body: some View {
        GeometryReader { geo in
            let insets = geo.safeAreaInsets
            TimelineView(.animation(paused: phase == .background)) { frame in
                Canvas { g, size in
                    let empty = world.size.width == 0, began = Date.now
                    world.fill(size, top: insets.top, bottom: insets.bottom)
                    guard world.size.width > 0 else { return }
                    if empty { clock.notice("\(world.fish.count) fish drawn in \(Int(Date.now.timeIntervalSince(began) * 1000)) ms") }
                    world.step(to: frame.date)
                    let lines = world.tank.lines
                    Stage(world: world, props: shelf.props(world, light ?? Mood(at: frame.date)), lean: tilt.now(), line: lines[line % lines.count]).draw(g)
                }
            }
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(SpatialTapGesture(coordinateSpace: .global).onEnded { tap($0.location) })
            .accessibilityElement()
            .accessibilityLabel("Fish tank, \(world.tank.count) containers")
            .accessibilityIdentifier("tank")
        }
        .overlay(alignment: .topTrailing) { buttons }
        .overlay(alignment: .bottom) { Version(size: 12).padding(.bottom, 4).allowsHitTesting(false).accessibilityIdentifier("version") }
        .sheet(isPresented: $showsList) { WhoIsHere(tank: tank, heard: heard) }
        .task(id: phase) { await listen() }
        .onChange(of: phase, initial: true) { _, now in
            now == .active ? tilt.start() : tilt.stop()
            // On a charger it stays on, like a tank on a desk.
            UIDevice.current.isBatteryMonitoringEnabled = true
            UIApplication.shared.isIdleTimerDisabled = now == .active && UIDevice.current.batteryState != .unplugged && UIDevice.current.batteryState != .unknown
        }
    }

    /// While the tank is open it follows the server, and the widgets hear about anything big.
    private func listen() async {
        guard phase == .active, Feed.address != nil else { return }
        while !Task.isCancelled {
            if let new = await Feed.ask(), !Task.isCancelled {
                let moved = new.all.map(\.state) != tank.all.map(\.state) || new.all.count != tank.all.count
                tank = new; heard = .now
                world.update(new)
                if moved { WidgetCenter.shared.reloadAllTimelines() }
            }
            try? await Task.sleep(for: .seconds(5))
        }
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button { next() } label: {
                Image(systemName: light.map(\.symbol) ?? "clock").frame(width: 30, height: 30)
            }
            .accessibilityLabel("Light: \(light?.rawValue ?? "by the clock")")
            .accessibilityIdentifier("light")
            Button { showsList = true } label: {
                Image(systemName: "list.bullet").frame(width: 30, height: 30)
            }
            .accessibilityLabel("Who is in the tank")
            .accessibilityIdentifier("list")
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .padding(.trailing, 14)
        .padding(.top, 6)
    }

    private func next() {
        let order: [Mood?] = [nil, .day, .dusk, .night]
        light = order[((order.firstIndex(of: light) ?? 0) + 1) % order.count]
        UserDefaults.standard.set(light?.rawValue, forKey: "lights")
    }

    private func tap(_ at: CGPoint) {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        let k = world.k, W = world.size.width
        if at.y > world.ground - 74 * k, at.x > W - 90 * k {
            line += 1 // the crab and its bubble
        } else if abs(at.x - W * 0.4) < 26 * k, at.y > world.ground - 42 * k {
            showsList = true // the little server
        } else {
            world.tap(at)
        }
    }
}

extension Mood {
    var symbol: String {
        switch self {
        case .day: "sun.max.fill"
        case .dusk: "sunset.fill"
        case .night: "moon.stars.fill"
        }
    }
}
