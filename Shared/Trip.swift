import Foundation

enum TransitMode: String, Codable, Hashable {
    case bus, tram, trolleybus, train, ferry, other

    init(apiMode: String) {
        switch apiMode {
        case "BUS", "COACH": self = .bus
        case "TRAM": self = .tram
        case "TROLLEYBUS": self = .trolleybus
        case "RAIL", "REGIONAL_RAIL", "REGIONAL_FAST_RAIL", "LONG_DISTANCE", "HIGHSPEED_RAIL",
             "NIGHT_RAIL", "SUBWAY", "METRO", "SUBURBAN":
            self = .train
        case "FERRY": self = .ferry
        default: self = .other
        }
    }

    var symbol: String {
        switch self {
        case .bus: "bus.fill"
        case .tram: "tram.fill"
        case .trolleybus: "bus.doubledecker.fill"
        case .train: "train.side.front.car"
        case .ferry: "ferry.fill"
        case .other: "arrow.triangle.turn.up.right.circle.fill"
        }
    }

    var displayName: String {
        switch self {
        case .bus: localized("Buss")
        case .tram: localized("Tramm")
        case .trolleybus: localized("Troll")
        case .train: localized("Rong")
        case .ferry: localized("Praam")
        case .other: localized("Liin")
        }
    }
}

struct WalkStep: Equatable, Hashable {
    /// The stop to walk to, or nil when walking home.
    var stopName: String?
    var meters: Int
    var minutes: Int
    var latitude: Double
    var longitude: Double
}

struct RideStep: Equatable, Hashable, Codable {
    var mode: TransitMode
    var line: String
    var headsign: String
    var fromStop: String
    var toStop: String
    var departure: Date
    var arrival: Date
    /// When the vehicle leaves the stop before `toStop` — time to get ready.
    var prepareToExit: Date
    var stopCount: Int
    var realTime: Bool
}

/// One instruction the user has to follow, in plain words.
enum TripStep: Equatable {
    case walk(WalkStep)
    case ride(RideStep)
}

struct Trip: Equatable {
    var steps: [TripStep]
    /// When to start walking to catch the first ride.
    var leaveAt: Date
    var arrival: Date

    var rides: [RideStep] {
        steps.compactMap { if case .ride(let ride) = $0 { ride } else { nil } }
    }
}

enum TripResult: Equatable {
    case transit(Trip)
    case walkOnly(minutes: Int, arrival: Date)
    case atHome
    case noRoute
}
