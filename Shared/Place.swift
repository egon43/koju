import CoreLocation

/// A saved destination, e.g. home, a hotel or a cinema.
struct Place: Codable, Equatable, Hashable {
    /// What the user recognises: "Cinamon Kosmos" or "Ehitajate tee 5".
    var name: String
    /// Street address under the name, when the name is a place rather than an address.
    var address: String? = nil
    var latitude: Double
    var longitude: Double

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var location: CLLocation {
        CLLocation(latitude: latitude, longitude: longitude)
    }
}
