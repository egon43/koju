import ActivityKit
import UserNotifications

/// Keeps the user on track after they've seen the route: a Live Activity on the lock screen
/// and timed alerts ("bus leaves in 2 min", "get off at the next stop").
///
/// Alerts are scheduled from the timetable, so they work without background location.
/// Real-time delays are not reflected yet (see README).
@MainActor
final class TripGuide: NSObject, UNUserNotificationCenterDelegate {
    static let shared = TripGuide()

    private let center = UNUserNotificationCenter.current()
    private var trip: Trip?
    private var activity: Activity<TripActivityAttributes>?

    /// Warn this long before the ride departs.
    static let departureWarning: TimeInterval = 2 * 60

    override init() {
        super.init()
        center.delegate = self
    }

    func start(trip: Trip, destinationName: String) {
        stop()
        self.trip = trip
        startActivity(trip: trip, destinationName: destinationName)
        Task { await scheduleAlerts(for: trip) }
    }

    func stop() {
        trip = nil
        center.removeAllPendingNotificationRequests()
        let activities = Activity<TripActivityAttributes>.activities
        activity = nil
        Task {
            for activity in activities {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    /// Called when the app comes back to the foreground: move the Live Activity to the current ride.
    func refresh(now: Date = .now) {
        guard let trip, let activity else { return }
        if now > trip.arrival.addingTimeInterval(10 * 60) {
            stop()
            return
        }
        let state = TripActivityAttributes.ContentState(trip: trip, now: now)
        Task {
            await activity.update(ActivityContent(state: state, staleDate: trip.arrival))
        }
    }

    // MARK: - Live Activity

    private func startActivity(trip: Trip, destinationName: String) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(
            state: TripActivityAttributes.ContentState(trip: trip),
            staleDate: trip.arrival.addingTimeInterval(5 * 60)
        )
        activity = try? Activity.request(
            attributes: TripActivityAttributes(destinationName: destinationName),
            content: content
        )
    }

    // MARK: - Alerts

    private func scheduleAlerts(for trip: Trip) async {
        // The system asks once; after that this is silent.
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted, self.trip == trip else { return }

        let now = Date.now
        for (index, ride) in trip.rides.enumerated() {
            let line = "\(ride.mode.displayName) \(ride.line)"
            add(
                id: "depart-\(index)",
                at: ride.departure.addingTimeInterval(-Self.departureWarning),
                after: now,
                title: localized("\(line) väljub 2 min pärast"),
                body: localized("Peatus: \(ride.fromStop)")
            )
            add(
                id: "exit-\(index)",
                at: ride.prepareToExit,
                after: now,
                title: localized("Välju järgmises peatuses"),
                body: ride.toStop
            )
        }
    }

    private func add(id: String, at date: Date, after now: Date, title: String, body: String) {
        let interval = date.timeIntervalSince(now)
        guard interval > 5 else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .active
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // Show alerts even while the app is open — the user may be staring at the route.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}
