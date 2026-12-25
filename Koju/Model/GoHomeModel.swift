import CoreLocation

/// The single flow of the app: where am I → how do I get to my destination fastest.
/// Shared so that Siri / Action Button / widgets can start it too.
@MainActor
final class GoHomeModel: ObservableObject {
    static let shared = GoHomeModel()

    enum Failure: Equatable {
        case locationDenied
        case locationUnavailable
        case network
    }

    enum State: Equatable {
        case idle
        case searching
        case result(TripResult)
        case failed(Failure)
    }

    @Published private(set) var state: State = .idle

    private let destinationStore = DestinationStore.shared
    private let locationProvider = LocationProvider()
    private var task: Task<Void, Never>?

    func start() {
        guard let destination = destinationStore.destination else { return }
        task?.cancel()
        TripGuide.shared.stop()
        state = .searching
        task = Task { await run(destination: destination) }
    }

    func reset() {
        task?.cancel()
        TripGuide.shared.stop()
        state = .idle
    }

    private func run(destination: Place) async {
        let here: CLLocation
        do {
            here = try await locationProvider.currentLocation()
        } catch LocationError.denied {
            state = .failed(.locationDenied)
            return
        } catch {
            if !Task.isCancelled { state = .failed(.locationUnavailable) }
            return
        }
        LastKnownLocation.save(here)

        do {
            let result = try await TripPlanner.find(from: here, to: destination)
            guard !Task.isCancelled else { return }
            state = .result(result)
            if case .transit(let trip) = result {
                TripGuide.shared.start(trip: trip, destinationName: destination.name)
            }
        } catch {
            if !Task.isCancelled { state = .failed(.network) }
        }
    }
}
