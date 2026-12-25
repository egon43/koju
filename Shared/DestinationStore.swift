import CoreLocation
import Foundation

/// Storage shared by the app and its widgets (App Group). Stays on the device.
enum SharedDefaults {
    static let appGroup = "group.ee.giffi.koju"

    /// Falls back to the app's own defaults if the App Group isn't available (e.g. unsigned builds).
    static let store = UserDefaults(suiteName: appGroup) ?? .standard
}

/// The one saved destination: home, a hotel, anywhere the user wants the big button to take them.
@MainActor
final class DestinationStore: ObservableObject {
    static let shared = DestinationStore()

    @Published var destination: Place? {
        didSet {
            save()
            WidgetReloader.reload()
        }
    }

    private let defaults: UserDefaults
    private nonisolated static let key = "destination"
    private nonisolated static let legacyKey = "home"

    init(defaults: UserDefaults = SharedDefaults.store) {
        self.defaults = defaults
        destination = Self.load(from: defaults)
    }

    /// Read-only access for widgets, which don't run on the main actor.
    nonisolated static func load(from defaults: UserDefaults = SharedDefaults.store) -> Place? {
        // Earlier builds stored "home" in the app's standard defaults.
        let data = defaults.data(forKey: key) ?? UserDefaults.standard.data(forKey: legacyKey)
        return data.flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
    }

    private func save() {
        if let destination, let data = try? JSONEncoder().encode(destination) {
            defaults.set(data, forKey: Self.key)
        } else {
            defaults.removeObject(forKey: Self.key)
        }
        UserDefaults.standard.removeObject(forKey: Self.legacyKey)
    }
}

/// The last place the app saw the user, so widgets have something when they can't get a fresh fix.
enum LastKnownLocation {
    private static let key = "lastLocation"

    static func save(_ location: CLLocation) {
        SharedDefaults.store.set(
            ["lat": location.coordinate.latitude, "lon": location.coordinate.longitude,
             "time": location.timestamp.timeIntervalSince1970],
            forKey: key
        )
    }

    static func load() -> CLLocation? {
        guard let value = SharedDefaults.store.dictionary(forKey: key),
              let lat = value["lat"] as? Double, let lon = value["lon"] as? Double else { return nil }
        let time = Date(timeIntervalSince1970: value["time"] as? Double ?? 0)
        return CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon),
            altitude: 0, horizontalAccuracy: 100, verticalAccuracy: -1, timestamp: time
        )
    }
}
