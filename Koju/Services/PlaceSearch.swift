import MapKit

/// One row in the destination search.
struct PlaceSuggestion: Identifiable {
    enum Source {
        /// Needs one more lookup for coordinates.
        case mapKit(MKLocalSearchCompletion)
        case resolved(Place)
    }

    let id = UUID()
    var title: String
    var subtitle: String
    var source: Source
}

/// Finds places by name or address as the user types: "Kosmos kino", "Mustakivi keskus", "Ehitajate tee 5".
///
/// Apple MapKit does the work: free, on-device, worldwide (tourists), and knows shops, cinemas, hotels.
/// Estonia's official address register (In-ADS) is the fallback when MapKit finds nothing.
@MainActor
final class PlaceSearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published private(set) var suggestions: [PlaceSuggestion] = []

    private let completer = MKLocalSearchCompleter()
    private let addressSearch = AddressSearch()
    private var query = ""
    private var fallbackTask: Task<Void, Never>?

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update(_ text: String) {
        query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        fallbackTask?.cancel()
        guard query.count >= 2 else {
            completer.cancel()
            suggestions = []
            return
        }
        completer.region = Self.searchRegion()
        completer.queryFragment = query
    }

    /// Looks up coordinates for the chosen row.
    func resolve(_ suggestion: PlaceSuggestion) async throws -> Place {
        switch suggestion.source {
        case .resolved(let place):
            return place
        case .mapKit(let completion):
            let response = try await MKLocalSearch(request: MKLocalSearch.Request(completion: completion)).start()
            guard let item = response.mapItems.first else { throw URLError(.cannotFindHost) }
            let placemark = item.placemark
            let street = Self.street(placemark)
            // When the place *is* an address ("Ehitajate tee 5"), show just the city under it.
            let address = street == suggestion.title
                ? placemark.locality
                : Self.shortAddress(placemark) ?? (suggestion.subtitle.isEmpty ? nil : suggestion.subtitle)
            return Place(
                name: suggestion.title,
                address: address,
                latitude: placemark.coordinate.latitude,
                longitude: placemark.coordinate.longitude
            )
        }
    }

    /// "Pärnu mnt 45, Tallinn" — short enough for the big button, unlike MapKit's full line
    /// with district, postcode and country.
    private static func shortAddress(_ placemark: MKPlacemark) -> String? {
        let parts = [street(placemark), placemark.locality ?? ""].filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    private static func street(_ placemark: MKPlacemark) -> String {
        [placemark.thoroughfare, placemark.subThoroughfare].compactMap { $0 }.joined(separator: " ")
    }

    /// Prefer places near the user; before we know where they are, prefer Estonia.
    private static func searchRegion() -> MKCoordinateRegion {
        if let here = LastKnownLocation.load() {
            return MKCoordinateRegion(center: here.coordinate, latitudinalMeters: 40_000, longitudinalMeters: 40_000)
        }
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 58.7, longitude: 25.0),
            latitudinalMeters: 400_000, longitudinalMeters: 400_000
        )
    }

    private func fallBackToAddressRegister() {
        let query = query
        fallbackTask = Task {
            let places = (try? await addressSearch.search(query)) ?? []
            guard !Task.isCancelled, query == self.query else { return }
            suggestions = places.map {
                PlaceSuggestion(title: $0.name, subtitle: $0.address ?? "", source: .resolved($0))
            }
        }
    }

    // MARK: - MKLocalSearchCompleterDelegate

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        MainActor.assumeIsolated {
            let rows = completer.results.prefix(6).map {
                PlaceSuggestion(title: $0.title, subtitle: $0.subtitle, source: .mapKit($0))
            }
            if rows.isEmpty {
                fallBackToAddressRegister()
            } else {
                suggestions = rows
            }
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        MainActor.assumeIsolated { fallBackToAddressRegister() }
    }
}
