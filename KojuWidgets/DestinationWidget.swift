import CoreLocation
import SwiftUI
import WidgetKit

/// Shows the saved destination, when to leave, and when you'd arrive — glanceable in a meeting.
/// Small and lock screen circle are just a button; medium, large and lock screen rectangle show the trip.
struct DestinationWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DestinationWidget", provider: TripProvider()) { entry in
            DestinationWidgetView(entry: entry)
                .environment(\.locale, AppLanguage.current.locale)
                .widgetURL(AppURL.go)
        }
        .configurationDisplayName("Koju")
        .description("Näed, millal pead minema hakkama ja millal kohal oled.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular])
    }
}

// MARK: - Timeline

struct TripEntry: TimelineEntry {
    var date: Date
    /// When the route was fetched.
    var updated: Date
    var destination: Place?
    /// nil when the route couldn't be fetched (no location, no network).
    var result: TripResult?
}

struct TripProvider: TimelineProvider {
    /// Transitous is a free community service, so ask it rarely: one request covers up to an hour of departures.
    static let longestWait: TimeInterval = 60 * 60
    static let shortestWait: TimeInterval = 30 * 60

    func placeholder(in context: Context) -> TripEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (TripEntry) -> Void) {
        if context.isPreview {
            completion(.sample)
        } else {
            Task { completion(await Self.entries(for: context.family)[0]) }
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TripEntry>) -> Void) {
        Task {
            let now = Date.now
            let entries = await Self.entries(for: context.family, now: now)
            completion(Timeline(entries: entries, policy: Self.refreshPolicy(for: entries, family: context.family, now: now)))
        }
    }

    /// The small widget and the lock screen circle are plain buttons: they show no trip and need no request.
    private static func showsTrip(_ family: WidgetFamily) -> Bool {
        family != .systemSmall && family != .accessoryCircular
    }

    /// Never empty.
    static func entries(for family: WidgetFamily, now: Date = .now) async -> [TripEntry] {
        let destination = DestinationStore.load()
        let unknown = [TripEntry(date: now, updated: now, destination: destination, result: nil)]
        guard let destination, showsTrip(family) else { return unknown }
        guard let here = await WidgetLocator().location() ?? LastKnownLocation.load() else { return unknown }

        let distance = here.distance(from: destination.location)
        if distance < TripPlanner.atHomeRadius {
            return [TripEntry(date: now, updated: now, destination: destination, result: .atHome)]
        }
        guard let response = try? await TransitousClient().plan(
            from: here.coordinate, to: destination.coordinate, searchWindow: Int(longestWait)
        ) else { return unknown }
        return TripPlanner
            .schedule(from: response, distanceToHome: distance, now: now, until: now.addingTimeInterval(longestWait))
            .map { TripEntry(date: $0.date, updated: now, destination: destination, result: $0.result) }
    }

    /// Ask again when the known trips run out, but not sooner than `shortestWait`.
    /// The app reloads the widget itself when the destination changes.
    static func refreshPolicy(for entries: [TripEntry], family: WidgetFamily, now: Date) -> TimelineReloadPolicy {
        guard showsTrip(family), let last = entries.last, last.destination != nil else { return .never }
        if last.result == nil {
            return .after(max(last.date, now.addingTimeInterval(shortestWait)))
        }
        return .after(now.addingTimeInterval(longestWait))
    }
}

/// One-shot location for the widget. Only works if the user allowed widgets to use location;
/// otherwise the provider falls back to where the app last saw the user.
@MainActor
private final class WidgetLocator: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    func location() async -> CLLocation? {
        guard manager.isAuthorizedForWidgetUpdates else { return nil }
        if let cached = manager.location, cached.timestamp.timeIntervalSinceNow > -5 * 60 {
            return cached
        }
        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.delegate = self
            manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
            manager.requestLocation()
            Task {
                try? await Task.sleep(for: .seconds(8))
                self.finish(nil)
            }
        }
    }

    private func finish(_ location: CLLocation?) {
        continuation?.resume(returning: location)
        continuation = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        MainActor.assumeIsolated { finish(locations.last) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { finish(nil) }
    }
}

extension TripEntry {
    static var sample: TripEntry {
        let now = Date.now
        let ride = RideStep(
            mode: .bus, line: "24A", headsign: "Kadaka", fromStop: "Vabaduse väljak", toStop: "Lehola",
            departure: now.addingTimeInterval(9 * 60), arrival: now.addingTimeInterval(26 * 60),
            prepareToExit: now.addingTimeInterval(24 * 60), stopCount: 9, realTime: false
        )
        let trip = Trip(
            steps: [
                .walk(WalkStep(stopName: "Vabaduse väljak", meters: 170, minutes: 3, latitude: 0, longitude: 0)),
                .ride(ride),
                .walk(WalkStep(stopName: nil, meters: 260, minutes: 4, latitude: 0, longitude: 0)),
            ],
            leaveAt: now.addingTimeInterval(6 * 60),
            arrival: now.addingTimeInterval(30 * 60)
        )
        return TripEntry(
            date: now,
            updated: now,
            destination: Place(name: "Hotel Telegraaf", latitude: 59.437, longitude: 24.745),
            result: .transit(trip)
        )
    }
}

// MARK: - Views

private struct DestinationWidgetView: View {
    var entry: TripEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall:
            // The button: yellow, just the name — same as the app icon.
            Text("KOJU")
                .font(.koju(Typeface.heavy, 44))
                .foregroundStyle(Color.onPrimary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .containerBackground(Color.primary, for: .widget)
                .accessibilityLabel(Text("Vii mind kohale"))
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Text("KOJU")
                    .font(.koju(Typeface.heavy, 16))
                    .minimumScaleFactor(0.6)
            }
            .containerBackground(.clear, for: .widget)
            .accessibilityLabel(Text("Vii mind kohale"))
        case .accessoryRectangular:
            LockScreenTripView(entry: entry)
                .containerBackground(.clear, for: .widget)
        default:
            TripCard(entry: entry, large: family == .systemLarge)
                .containerBackground(Color.surface, for: .widget)
        }
    }
}

private struct LockScreenTripView: View {
    var entry: TripEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(entry.destination?.name ?? "KOJU")
                .font(.koju(Typeface.bold, 15))
                .lineLimit(1)
            switch entry.result {
            case .transit(let trip):
                Text("Mine \(trip.leaveAt, style: .time)")
                    .font(.koju(Typeface.semibold, 15))
                Text("Kohal \(trip.arrival, style: .time)")
                    .font(.koju(Typeface.medium, 13))
            case .walkOnly(_, let arrival):
                Text("Kõnni · kohal \(arrival, style: .time)")
                    .font(.koju(Typeface.semibold, 15))
            case .atHome:
                Text("Oled kohal!")
                    .font(.koju(Typeface.semibold, 15))
            case .noRoute, nil:
                Text("Vajuta, et teed näha")
                    .font(.koju(Typeface.medium, 13))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Medium and large: destination, when to leave (the one yellow thing), when you'd arrive.
private struct TripCard: View {
    var entry: TripEntry
    var large: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: large ? 14 : 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.destination?.name ?? localized("Vali sihtkoht"))
                    .font(.koju(Typeface.bold, large ? 24 : 19))
                    .foregroundStyle(Color.ink)
                    .lineLimit(large ? 2 : 1)
                Spacer(minLength: 8)
                Text("KOJU")
                    .font(.koju(Typeface.heavy, 13))
                    .foregroundStyle(Color.onPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.primary))
            }

            switch entry.result {
            case .transit(let trip):
                TimesRow(leaveAt: trip.leaveAt, arrival: trip.arrival, large: large)
                if let ride = trip.rides.first {
                    if large { Divider() }
                    RideLine(ride: ride, transfers: trip.rides.count - 1, large: large)
                }
                if large {
                    Spacer(minLength: 0)
                    Text("Uuendatud \(entry.updated, style: .time)")
                        .font(.koju(Typeface.medium, 12))
                        .foregroundStyle(Color.inkSecondary)
                }
            case .walkOnly(let minutes, let arrival):
                Message(title: "Kõnni kohale", detail: Text("\(minutes) min · kohal kell \(arrival, style: .time)"), large: large)
            case .atHome:
                Message(title: "Oled kohal!", detail: nil, large: large)
            case .noRoute:
                Message(title: "Praegu ei sõida sinna ükski buss", detail: Text("Kutsu takso või kõnni."), large: large)
            case nil:
                if entry.destination == nil {
                    Message(title: "Ava Koju ja vali sihtkoht", detail: nil, large: large)
                } else {
                    Message(title: "Vajuta, et teed näha", detail: nil, large: large)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct TimesRow: View {
    var leaveAt: Date
    var arrival: Date
    var large: Bool

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "Hakka liikuma")
                Text(leaveAt, style: .time)
                    .font(.koju(Typeface.heavy, large ? 44 : 30))
                    .foregroundStyle(Color.ink)
                // Counts down by itself, no timeline reload needed.
                Group {
                    if leaveAt > .now {
                        Text(timerInterval: Date.now...leaveAt, countsDown: true)
                            .monospacedDigit()
                    } else {
                        Text("kohe")
                    }
                }
                .font(.koju(Typeface.semibold, large ? 16 : 13))
                .foregroundStyle(Color.onPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Capsule().fill(Color.primary))
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Eyebrow(text: "Kohal kell")
                Text(arrival, style: .time)
                    .font(.koju(Typeface.bold, large ? 44 : 30))
                    .foregroundStyle(Color.inkSecondary)
            }
        }
    }
}

private struct RideLine: View {
    var ride: RideStep
    var transfers: Int
    var large: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: ride.mode.symbol)
                .font(.system(size: large ? 18 : 14, weight: .semibold))
            Text(ride.line)
                .font(.koju(Typeface.bold, large ? 18 : 14))
                .foregroundStyle(Color.onInk)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.ink))
            VStack(alignment: .leading, spacing: 1) {
                Text(ride.fromStop)
                    .font(.koju(Typeface.semibold, large ? 17 : 14))
                    .lineLimit(1)
                if large {
                    Text("Välju: \(ride.toStop)")
                        .font(.koju(Typeface.regular, 15))
                        .foregroundStyle(Color.inkSecondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            Text(ride.departure, style: .time)
                .font(.koju(Typeface.semibold, large ? 17 : 14))
        }
        .foregroundStyle(Color.ink)
        if large && transfers > 0 {
            Text("+ \(transfers) ümberistumist")
                .font(.koju(Typeface.medium, 14))
                .foregroundStyle(Color.inkSecondary)
        }
    }
}

private struct Message: View {
    var title: LocalizedStringKey
    var detail: Text?
    var large: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if large { Spacer(minLength: 0) }
            Text(title)
                .font(.koju(Typeface.bold, large ? 26 : 20))
                .foregroundStyle(Color.ink)
            detail?
                .font(.koju(Typeface.regular, large ? 17 : 14))
                .foregroundStyle(Color.inkSecondary)
            if large { Spacer(minLength: 0) }
        }
    }
}

#Preview("Large", as: .systemLarge) {
    DestinationWidget()
} timeline: {
    TripEntry.sample
}

#Preview("Medium", as: .systemMedium) {
    DestinationWidget()
} timeline: {
    TripEntry.sample
}

#Preview("Lock screen", as: .accessoryRectangular) {
    DestinationWidget()
} timeline: {
    TripEntry.sample
}
