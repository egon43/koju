import CoreLocation
import Foundation

/// Turns a routing response into one simple answer: the trip that gets you home first.
enum TripPlanner {
    /// Closer than this, we just tell the user they are home.
    static let atHomeRadius: Double = 120
    /// Walking wins if it arrives at most this much later than the best transit trip.
    static let walkPreferenceSlack: TimeInterval = 3 * 60
    /// Walk legs shorter than this (e.g. changing platforms) are not shown as a separate step.
    static let tinyWalkMeters: Double = 40

    static func bestResult(from response: PlanResponse, distanceToHome: Double, now: Date = .now) -> TripResult {
        if distanceToHome < atHomeRadius { return .atHome }

        // Trips that are still catchable, earliest arrival first, fewer transfers as a tie-breaker.
        let transit = response.itineraries
            .filter { $0.legs.contains { !$0.isWalk } && $0.startTime >= now.addingTimeInterval(-60) }
            .sorted { ($0.endTime, $0.transfers) < ($1.endTime, $1.transfers) }
            .first

        let walk = response.direct
            .filter { $0.legs.allSatisfy(\.isWalk) }
            .min { $0.duration < $1.duration }

        if let walk {
            let walkArrival = now.addingTimeInterval(TimeInterval(walk.duration))
            if transit == nil || walkArrival <= transit!.endTime.addingTimeInterval(walkPreferenceSlack) {
                return .walkOnly(minutes: minutes(walk.duration), arrival: walkArrival)
            }
        }

        guard let transit else { return .noRoute }
        return .transit(trip(from: transit))
    }

    static func trip(from itinerary: Itinerary) -> Trip {
        var steps: [TripStep] = []
        for (index, leg) in itinerary.legs.enumerated() {
            let isLast = index == itinerary.legs.count - 1
            if leg.isWalk {
                let meters = leg.distance ?? 0
                if meters < tinyWalkMeters && !isLast { continue }
                steps.append(.walk(WalkStep(
                    stopName: isLast ? nil : leg.to.name,
                    meters: Int(meters.rounded()),
                    minutes: minutes(leg.duration),
                    latitude: leg.to.lat,
                    longitude: leg.to.lon
                )))
            } else {
                let intermediate = leg.intermediateStops ?? []
                steps.append(.ride(RideStep(
                    mode: TransitMode(apiMode: leg.mode),
                    line: leg.routeShortName ?? "",
                    headsign: leg.headsign ?? leg.to.name,
                    fromStop: leg.from.name,
                    toStop: leg.to.name,
                    departure: leg.startTime,
                    arrival: leg.endTime,
                    prepareToExit: intermediate.last?.departure ?? leg.startTime,
                    stopCount: intermediate.count + 1,
                    realTime: leg.realTime ?? false
                )))
            }
        }
        return Trip(steps: steps, leaveAt: itinerary.startTime, arrival: itinerary.endTime)
    }

    /// The whole search: from a location to a destination, one simple answer.
    static func find(from here: CLLocation, to destination: Place, client: TransitousClient = TransitousClient()) async throws -> TripResult {
        let distance = here.distance(from: destination.location)
        if distance < atHomeRadius { return .atHome }
        let response = try await client.plan(from: here.coordinate, to: destination.coordinate)
        return bestResult(from: response, distanceToHome: distance)
    }

    /// What to show from `now` until `end`, worked out from a single response: when one trip has left,
    /// the next one takes its place. Lets the widget stay current without asking the server again.
    ///
    /// A nil result means the response has run out of trips and the answer isn't known until the next request.
    static func schedule(
        from response: PlanResponse, distanceToHome: Double, now: Date, until end: Date
    ) -> [(date: Date, result: TripResult?)] {
        var schedule: [(date: Date, result: TripResult?)] = []
        var date = now
        while date < end {
            let result = bestResult(from: response, distanceToHome: distanceToHome, now: date)
            switch result {
            case .transit(let trip):
                schedule.append((date, result))
                // `bestResult` accepts trips that left up to a minute ago, so step just past that.
                date = max(trip.leaveAt.addingTimeInterval(61), date.addingTimeInterval(1))
            case .walkOnly:
                // The arrival time moves along with the clock.
                schedule.append((date, result))
                date = date.addingTimeInterval(5 * 60)
            case .atHome:
                schedule.append((date, result))
                return schedule
            case .noRoute:
                schedule.append((date, schedule.isEmpty ? result : nil))
                return schedule
            }
        }
        return schedule
    }

    static func minutes(_ seconds: Int) -> Int {
        max(1, Int((Double(seconds) / 60).rounded(.up)))
    }
}
