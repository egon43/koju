import SwiftUI

struct ResultView: View {
    var result: TripResult
    var home: Place
    @ObservedObject private var model = GoHomeModel.shared

    private var isWalkOnly: Bool {
        if case .walkOnly = result { true } else { false }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                switch result {
                case .atHome:
                    BigMessage(doodle: .laying, title: "Oled kohal!", subtitle: nil)
                case .walkOnly(let minutes, let arrival):
                    BigMessage(
                        doodle: .strolling,
                        title: "Kõnni kohale",
                        subtitle: Text("\(minutes) min · kohal kell \(arrival, style: .time)")
                    )
                    MapsButton(place: home, prominent: true)
                case .noRoute:
                    BigMessage(
                        doodle: .meditating,
                        title: "Praegu ei sõida sinna ükski buss",
                        subtitle: Text("Kutsu takso või kõnni.")
                    )
                case .transit(let trip):
                    VStack(alignment: .leading, spacing: 4) {
                        Eyebrow(text: "Kohal kell")
                        Text(trip.arrival, style: .time)
                            .font(.kojuTitle)
                            .foregroundStyle(Color.ink)
                    }
                    .padding(.bottom, 8)
                    let firstRide = trip.steps.firstIndex { if case .ride = $0 { true } else { false } }
                    ForEach(Array(trip.steps.enumerated()), id: \.offset) { index, step in
                        StepCard(step: step, highlighted: index == 0, isNextDeparture: index == firstRide)
                    }
                }

                VStack(spacing: 10) {
                    if result != .atHome {
                        EscapeButtons(home: home, showWalk: !isWalkOnly)
                    }
                    Button {
                        model.start()
                    } label: {
                        Label("Otsi uuesti", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.secondary)
                }
                .padding(.top, 10)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .background(Color.paper)
    }
}

/// One instruction. The current step is inverted (black card) so it's impossible to miss.
private struct StepCard: View {
    var step: TripStep
    var highlighted: Bool
    /// The departure the user must catch — the one place we use the primary color.
    var isNextDeparture = false

    private var foreground: Color { highlighted ? .onInk : .ink }
    private var secondary: Color { highlighted ? .onInk.opacity(0.65) : .inkSecondary }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            icon
                .font(.system(size: 24, weight: .semibold))
                .frame(width: 52, height: 52)
                .background(Circle().fill(Color.paper))
                .foregroundStyle(Color.ink)

            VStack(alignment: .leading, spacing: 6) {
                details
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(foreground)
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(highlighted ? Color.ink : Color.surface))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var icon: some View {
        switch step {
        case .walk: Image(systemName: "figure.walk")
        case .ride(let ride): Image(systemName: ride.mode.symbol)
        }
    }

    @ViewBuilder
    private var details: some View {
        switch step {
        case .walk(let walk):
            if let stopName = walk.stopName {
                Eyebrow(text: "Kõnni peatusesse", color: secondary)
                Text(stopName)
                    .font(.kojuHeadline)
                Text("\(walk.meters) m · \(walk.minutes) min")
                    .font(.kojuBody)
                    .foregroundStyle(secondary)
                if highlighted {
                    MapsButton(place: Place(name: stopName, latitude: walk.latitude, longitude: walk.longitude), onDark: true)
                        .padding(.top, 8)
                }
            } else {
                Eyebrow(text: "Lõpuks", color: secondary)
                Text("Kõnni kohale")
                    .font(.kojuHeadline)
                Text("\(walk.meters) m · \(walk.minutes) min")
                    .font(.kojuBody)
                    .foregroundStyle(secondary)
            }

        case .ride(let ride):
            Eyebrow(verbatim: ride.mode.displayName, color: secondary)
            HStack(spacing: 10) {
                Text(ride.line)
                    .font(.kojuBadge)
                    .foregroundStyle(highlighted ? Color.ink : Color.onInk)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(highlighted ? Color.paper : Color.ink))
                Image(systemName: "arrow.right")
                    .font(.system(size: 16, weight: .bold))
                Text(ride.headsign)
                    .font(.kojuSubheadline)
                    .lineLimit(2)
            }
            TimelineView(.periodic(from: .now, by: 15)) { context in
                DepartureText(departure: ride.departure, now: context.date, realTime: ride.realTime, highlighted: highlighted, emphasized: isNextDeparture)
            }
            .padding(.top, 2)

            Rectangle()
                .fill(secondary.opacity(0.3))
                .frame(height: 1)
                .padding(.vertical, 8)

            Eyebrow(text: "Välju peatuses", color: secondary)
            Text(ride.toStop)
                .font(.kojuHeadline)
            Text("\(ride.stopCount) peatust")
                .font(.kojuBody)
                .foregroundStyle(secondary)
        }
    }
}

private struct DepartureText: View {
    var departure: Date
    var now: Date
    var realTime: Bool
    var highlighted: Bool
    var emphasized: Bool

    var body: some View {
        let minutes = Int(departure.timeIntervalSince(now) / 60)
        HStack(spacing: 8) {
            Group {
                if minutes <= 0 {
                    Text("väljub kohe")
                } else {
                    Text("väljub \(minutes) min pärast")
                }
            }
            .font(.kojuButton)
            .padding(.horizontal, emphasized ? 14 : 0)
            .padding(.vertical, emphasized ? 7 : 0)
            .foregroundStyle(emphasized ? Color.onPrimary : (highlighted ? Color.onInk : Color.ink))
            .background {
                if emphasized {
                    Capsule().fill(Color.primary)
                }
            }

            Text(departure, style: .time)
                .font(.kojuBody)
                .foregroundStyle(highlighted ? Color.onInk.opacity(0.65) : Color.inkSecondary)

            if realTime {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.system(size: 14, weight: .semibold))
                    .accessibilityLabel(Text("reaalajas"))
            }
        }
    }
}

private struct BigMessage: View {
    var doodle: Doodle
    var title: LocalizedStringKey
    var subtitle: Text?

    var body: some View {
        VStack(spacing: 16) {
            DoodleView(doodle: doodle, height: 220)
            Text(title)
                .font(.kojuTitle)
                .foregroundStyle(Color.ink)
                .multilineTextAlignment(.center)
            subtitle?
                .font(.kojuBody)
                .foregroundStyle(Color.inkSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

/// Taxi and walking are always one tap away — the safety net when buses don't work out.
struct EscapeButtons: View {
    var home: Place
    var showWalk = true
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(spacing: 10) {
            Button {
                openTaxi()
            } label: {
                Label("Kutsu takso", systemImage: "car.fill")
            }
            .buttonStyle(.secondary)

            if showWalk {
                MapsButton(place: home, title: "Kõnni kaardiga")
            }
        }
    }

    private func openTaxi() {
        // Bolt is Estonian and widely available here. Falls back to the App Store if not installed.
        openURL(URL(string: "bolt://")!) { accepted in
            if !accepted {
                openURL(URL(string: "https://apps.apple.com/app/id675033630")!)
            }
        }
    }
}

/// Opens Apple Maps with walking directions to a place.
struct MapsButton: View {
    var place: Place
    var title: LocalizedStringKey = "Näita teed kaardil"
    var prominent = false
    /// Used inside the black step card.
    var onDark = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        let button = Button {
            var components = URLComponents(string: "https://maps.apple.com/")!
            components.queryItems = [
                URLQueryItem(name: "daddr", value: "\(place.latitude),\(place.longitude)"),
                URLQueryItem(name: "dirflg", value: "w"),
            ]
            openURL(components.url!)
        } label: {
            Label(title, systemImage: "map")
        }

        if onDark {
            button.buttonStyle(OnDarkButtonStyle())
        } else if prominent {
            button.buttonStyle(.primary)
        } else {
            button.buttonStyle(.secondary)
        }
    }
}

private struct OnDarkButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.kojuButton)
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Capsule().fill(Color.paper.opacity(configuration.isPressed ? 0.8 : 1)))
    }
}
