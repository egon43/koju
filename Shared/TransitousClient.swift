import CoreLocation

/// Client for the Transitous routing API (MOTIS), https://transitous.org.
/// Free community service covering Estonia (peatus.ee GTFS) and many other countries.
/// Later this can point at our own MOTIS instance without app changes.
struct TransitousClient {
    var baseURL = URL(string: "https://api.transitous.org")!
    var session: URLSession = .shared

    private static let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"

    /// Transitous asks every app to say who it is and how to reach its authors: https://transitous.org/api/
    static let userAgent = "Koju-iOS/\(appVersion) (https://github.com/egon43/koju)"

    /// - Parameter searchWindow: how far ahead to look for departures, in seconds. The server's default is short;
    ///   the widget asks for more at once so that it can ask less often.
    func plan(
        from: CLLocationCoordinate2D, to: CLLocationCoordinate2D, searchWindow: Int? = nil
    ) async throws -> PlanResponse {
        var components = URLComponents(url: baseURL.appending(path: "api/v1/plan"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "fromPlace", value: "\(from.latitude),\(from.longitude)"),
            URLQueryItem(name: "toPlace", value: "\(to.latitude),\(to.longitude)"),
            URLQueryItem(name: "numItineraries", value: "5"),
        ]
        if let searchWindow {
            components.queryItems?.append(URLQueryItem(name: "searchWindow", value: "\(searchWindow)"))
        }
        var request = URLRequest(url: components.url!)
        request.timeoutInterval = 20
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try PlanResponse.decode(data)
    }
}

// MARK: - Response

struct PlanResponse: Decodable {
    var itineraries: [Itinerary]
    var direct: [Itinerary]

    static func decode(_ data: Data) throws -> PlanResponse {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            if let date = Self.isoPlain.date(from: string) ?? Self.isoFractional.date(from: string) {
                return date
            }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(string)"))
        }
        return try decoder.decode(PlanResponse.self, from: data)
    }

    private static let isoPlain = ISO8601DateFormatter()
    private static let isoFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        itineraries = try container.decodeIfPresent([Itinerary].self, forKey: .itineraries) ?? []
        direct = try container.decodeIfPresent([Itinerary].self, forKey: .direct) ?? []
    }

    private enum CodingKeys: String, CodingKey { case itineraries, direct }
}

struct Itinerary: Decodable {
    var duration: Int
    var startTime: Date
    var endTime: Date
    var transfers: Int
    var legs: [Leg]
}

struct Leg: Decodable {
    var mode: String
    var from: LegPlace
    var to: LegPlace
    var duration: Int
    var distance: Double?
    var startTime: Date
    var endTime: Date
    var routeShortName: String?
    var headsign: String?
    var realTime: Bool?
    var intermediateStops: [LegPlace]?

    var isWalk: Bool { mode == "WALK" }
}

struct LegPlace: Decodable {
    var name: String
    var lat: Double
    var lon: Double
    var stopId: String?
    var arrival: Date?
    var departure: Date?
}
