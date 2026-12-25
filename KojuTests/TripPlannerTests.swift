import Foundation
import Testing
@testable import Koju

struct TripPlannerTests {
    private func fixture() throws -> PlanResponse {
        let url = try #require(Bundle(for: BundleToken.self).url(forResource: "plan_tallinn", withExtension: "json"))
        return try PlanResponse.decode(Data(contentsOf: url))
    }

    @Test func decodesTransitousResponse() throws {
        let response = try fixture()
        #expect(!response.itineraries.isEmpty)
        #expect(response.itineraries[0].legs.contains { $0.mode == "BUS" })
    }

    @Test func picksEarliestArrivalAsSimpleSteps() throws {
        let response = try fixture()
        let now = try #require(response.itineraries.map(\.startTime).min())

        guard case .transit(let trip) = TripPlanner.bestResult(from: response, distanceToHome: 4000, now: now) else {
            Issue.record("Expected a transit trip")
            return
        }
        let earliest = try #require(response.itineraries.map(\.endTime).min())
        #expect(trip.arrival == earliest)
        // "Leave at" is when to start walking to the first stop — what the widget shows.
        let chosen = try #require(response.itineraries.first { $0.endTime == earliest })
        #expect(trip.leaveAt == chosen.startTime)

        // Walk to stop → ride → walk home.
        guard case .walk(let first) = trip.steps.first, case .walk(let last) = trip.steps.last else {
            Issue.record("Trip should start and end with walking")
            return
        }
        #expect(first.stopName == "Vabaduse väljak")
        #expect(last.stopName == nil)

        // The "get ready" alert fires when leaving the stop before the exit stop.
        let ride = try #require(trip.rides.first)
        #expect(ride.prepareToExit > ride.departure)
        #expect(ride.prepareToExit < ride.arrival)
    }

    @Test func dropsTinyTransferWalks() throws {
        let response = try fixture()
        let withTransfer = try #require(response.itineraries.first { $0.transfers == 1 })
        let trip = TripPlanner.trip(from: withTransfer)
        // 5 legs (walk, bus, 0 m transfer walk, bus, walk) → 4 steps.
        #expect(withTransfer.legs.count == 5)
        #expect(trip.steps.count == 4)
    }

    @Test func nearHomeMeansAtHome() throws {
        let response = try fixture()
        #expect(TripPlanner.bestResult(from: response, distanceToHome: 50) == .atHome)
    }

    @Test func liveActivityFollowsProgress() throws {
        let response = try fixture()
        let withTransfer = try #require(response.itineraries.first { $0.transfers == 1 })
        let trip = TripPlanner.trip(from: withTransfer)
        let rides = trip.rides
        #expect(rides.count == 2)

        let before = TripActivityAttributes.ContentState(trip: trip, now: rides[0].departure.addingTimeInterval(-60))
        #expect(before.ride == rides[0])
        #expect(before.ridesAfter == 1)

        let onSecond = TripActivityAttributes.ContentState(trip: trip, now: rides[0].arrival.addingTimeInterval(1))
        #expect(onSecond.ride == rides[1])
        #expect(onSecond.ridesAfter == 0)

        let walkingHome = TripActivityAttributes.ContentState(trip: trip, now: trip.arrival.addingTimeInterval(-30))
        #expect(walkingHome.ride == nil)
    }

    @Test func departedTripsAreIgnored() throws {
        let response = try fixture()
        let afterAll = try #require(response.itineraries.map(\.startTime).max()).addingTimeInterval(3600)
        #expect(TripPlanner.bestResult(from: response, distanceToHome: 4000, now: afterAll) == .noRoute)
    }

    @Test func scheduleMovesOnToTheNextTripWithoutANewRequest() throws {
        let response = try fixture()
        let now = try #require(response.itineraries.map(\.startTime).min())
        let end = now.addingTimeInterval(6 * 3600)
        let schedule = TripPlanner.schedule(from: response, distanceToHome: 4000, now: now, until: end)

        #expect(schedule.first?.date == now)
        #expect(schedule.count > 2)
        #expect(zip(schedule, schedule.dropFirst()).allSatisfy { $0.date < $1.date })
        // Every shown trip can still be caught when it appears.
        for (date, result) in schedule {
            if case .transit(let trip) = result { #expect(trip.leaveAt >= date.addingTimeInterval(-60)) }
        }
        // Out of trips: unknown, not "no buses".
        #expect(try #require(schedule.last).result == nil)
    }

    @Test func scheduleWithoutAnyTripSaysNoRoute() throws {
        let response = try fixture()
        let afterAll = try #require(response.itineraries.map(\.startTime).max()).addingTimeInterval(3600)
        let schedule = TripPlanner.schedule(
            from: response, distanceToHome: 4000, now: afterAll, until: afterAll.addingTimeInterval(3600)
        )
        #expect(schedule.count == 1)
        #expect(schedule.first?.result == .noRoute)
    }

    @Test func userAgentNamesAppVersionAndContact() {
        #expect(TransitousClient.userAgent.wholeMatch(of: /Koju-iOS\/\d+(\.\d+)+ \(https:\/\/.+\)/) != nil)
    }
}

private final class BundleToken {}
