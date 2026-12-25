import ActivityKit
import Foundation

/// Live Activity on the lock screen and Dynamic Island while travelling home.
struct TripActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// The ride the user is waiting for or sitting in. Nil once only walking home is left.
        var ride: RideStep?
        /// Rides after this one (transfers).
        var ridesAfter: Int
        var arrival: Date
    }

    var destinationName: String
}

extension TripActivityAttributes.ContentState {
    /// What matters at `now`: the first ride that hasn't reached its exit stop yet.
    init(trip: Trip, now: Date = .now) {
        let remaining = trip.rides.filter { $0.arrival > now }
        self.init(ride: remaining.first, ridesAfter: max(0, remaining.count - 1), arrival: trip.arrival)
    }
}

enum AppURL {
    static let scheme = "koju"
    /// Starts the route search (widgets, Action Button).
    static let go = URL(string: "koju://go")!
}
