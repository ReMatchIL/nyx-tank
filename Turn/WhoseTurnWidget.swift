import SwiftUI
import WidgetKit

struct TurnEntry: TimelineEntry {
    let date: Date
    let project: Project
    /// How things stood at this moment. Nothing here means the server never answered.
    let checked: Date?
}

struct TurnProvider: AppIntentTimelineProvider {
    private func entry(_ pick: PickProject) -> TurnEntry { TurnEntry(date: .now, project: Board.project(pick.project?.id, name: pick.project?.name), checked: Line.isReal ? Line.heard : .now) }

    func placeholder(in context: Context) -> TurnEntry { entry(PickProject()) }
    func snapshot(for pick: PickProject, in context: Context) async -> TurnEntry { entry(pick) }

    func timeline(for pick: PickProject, in context: Context) async -> Timeline<TurnEntry> {
        let pause = await Line.ask()
        await Line.report(WidgetCenter.shared.currentPushInfo?.token)
        let first = entry(pick)
        var entries = [first]
        // The time and the hands run by themselves. Only the falling flag needs a new picture, and its moment is known.
        if let falls = first.project.flagFalls, falls > first.date {
            entries.append(TurnEntry(date: falls, project: first.project, checked: first.checked))
        }
        // iOS allows a few dozen fresh looks a day.
        return Timeline(entries: entries, policy: .after(first.date.addingTimeInterval(pause)))
    }
}

struct TurnView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TurnEntry

    private var project: Project { entry.project }
    private var paint: Paint { Paint(project, at: entry.date) }
    private var headline: String {
        switch project.turn?.side {
        case .you: "Your turn"
        case .claude: "Claude's turn"
        case nil: project.note == nil ? "All clear" : "No idea"
        }
    }
    private var what: String { project.turn?.what ?? project.note ?? "Nobody is waiting for anybody here." }

    var body: some View {
        GeometryReader { geo in
            Group {
                switch family {
                case .systemSmall: small(geo.size.width / 170)
                case .systemMedium: medium(geo.size.width / 364)
                default: large(geo.size.width / 364)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(paint.ink)
        .containerBackground(for: .widget) { paint.ground }
    }

    private func small(_ k: CGFloat) -> some View {
        VStack(spacing: 0) {
            name(k)
            Spacer(minLength: 0)
            clock(130 * k)
            Spacer(minLength: 0)
            if project.turn == nil {
                Text(headline).font(.system(size: 23 * k, weight: .bold))
            } else {
                time(29 * k, .center)
            }
        }
        .padding(.horizontal, 14 * k).padding(.vertical, 13 * k)
    }

    private func medium(_ k: CGFloat) -> some View {
        HStack(alignment: .top, spacing: 16 * k) {
            VStack(alignment: .leading, spacing: 0) {
                name(k)
                Spacer(minLength: 0)
                clock(166 * k)
            }
            .frame(width: 166 * k)
            VStack(alignment: .leading, spacing: 0) {
                Text(headline).font(.system(size: 14 * k, weight: .semibold)).frame(height: 20 * k)
                time(35 * k, .leading).padding(.top, 2 * k).padding(.bottom, 5 * k)
                question(k, lines: 3)
                Spacer(minLength: 0)
                checked(12 * k)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16 * k)
        .overlay(alignment: .topTrailing) { again(k) }
    }

    private func large(_ k: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                name(k)
                Spacer(minLength: 8 * k)
                checked(13 * k).padding(.trailing, 28 * k)
            }
            clock(274 * k).frame(maxWidth: .infinity).padding(.top, 8 * k).padding(.bottom, 10 * k)
            HStack(alignment: .firstTextBaseline) {
                Text(headline).font(.system(size: 19 * k, weight: .semibold)).fixedSize()
                time(36 * k, .trailing)
            }
            question(k, lines: 2).padding(.top, 2 * k)
            Spacer(minLength: 0)
            ForEach(project.others.prefix(2), id: \.self) { other in
                HStack {
                    Text("\(other.side == .you ? "You" : "Claude"): \(other.what)").lineLimit(1)
                    Spacer(minLength: 12 * k)
                    Text(other.since, style: .timer).monospacedDigit().multilineTextAlignment(.trailing).frame(width: 80 * k, alignment: .trailing)
                }
                .font(.system(size: 13.5 * k))
                .frame(height: 21 * k)
            }
        }
        .padding(.horizontal, 18 * k).padding(.vertical, 16 * k)
        .overlay(alignment: .topTrailing) { again(k) }
    }

    private func name(_ k: CGFloat) -> some View {
        Text(project.name).font(.system(size: 15 * k, weight: .semibold)).lineLimit(1).frame(height: 20 * k)
    }

    private func clock(_ width: CGFloat) -> some View {
        ChessClock(project: project, date: entry.date, paint: paint, width: width)
    }

    /// Counts by itself, without a refresh.
    @ViewBuilder
    private func time(_ size: CGFloat, _ side: TextAlignment) -> some View {
        if let since = project.turn?.since {
            Text(since, style: .timer)
                .font(.system(size: size, weight: .bold)).monospacedDigit().tracking(-size * 0.03)
                .lineLimit(1).minimumScaleFactor(0.6)
                .multilineTextAlignment(side)
                .frame(maxWidth: .infinity, alignment: side == .leading ? .leading : side == .trailing ? .trailing : .center)
        }
    }

    private func question(_ k: CGFloat, lines: Int) -> some View {
        Text(what).font(.system(size: 14.5 * k, weight: .medium)).lineLimit(lines).fixedSize(horizontal: false, vertical: true)
    }

    private func checked(_ size: CGFloat) -> some View {
        Text(entry.checked.map { "Checked \($0.formatted(.dateTime.hour().minute()))" } ?? "Not checked yet").font(.system(size: size)).lineLimit(1)
    }

    private func again(_ k: CGFloat) -> some View {
        Button(intent: LookAgain(project.id)) {
            Image(systemName: "arrow.clockwise").font(.system(size: 14 * k, weight: .bold))
                .frame(width: 44 * k, height: 44 * k).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Look again")
        .padding(.top, 4 * k).padding(.trailing, 4 * k)
    }
}

@main
struct WhoseTurnWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "WhoseTurn", intent: PickProject.self, provider: TurnProvider()) { TurnView(entry: $0) }
            .configurationDisplayName("Whose Turn")
            .description("Where one Claude project stands: who has to move, and for how long.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            .contentMarginsDisabled()
            .pushHandler(TurnPush.self)
            // The color says whose turn it is, so iOS shouldn't take it away.
            .containerBackgroundRemovable(false)
    }
}
