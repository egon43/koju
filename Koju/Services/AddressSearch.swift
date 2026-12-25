import Foundation

/// Estonian official address search (In-AKS, Maa- ja Ruumiamet). Free, no API key.
struct AddressSearch {
    var session: URLSession = .shared

    func search(_ query: String) async throws -> [Place] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return [] }

        var components = URLComponents(string: "https://aks.geoportaal.ee/inaks/inaadress/gazetteer")!
        components.queryItems = [
            URLQueryItem(name: "address", value: trimmed),
            URLQueryItem(name: "results", value: "6"),
        ]
        let (data, _) = try await session.data(from: components.url!)
        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.addresses.compactMap(\.place)
    }

    private struct Response: Decodable {
        var addresses: [Address]

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            addresses = try container.decodeIfPresent([Address].self, forKey: .addresses) ?? []
        }

        private enum CodingKeys: String, CodingKey { case addresses }
    }

    private struct Address: Decodable {
        var ipikkaadress: String?
        var aadresstekst: String?
        var omavalitsus: String?
        var viitepunkt_b: String?
        var viitepunkt_l: String?

        var place: Place? {
            guard let lat = viitepunkt_b.flatMap(Double.init),
                  let lon = viitepunkt_l.flatMap(Double.init) else { return nil }
            // "Ehitajate tee 5" + "Tallinn" reads better than the full county path.
            let street = aadresstekst?.isEmpty == false ? aadresstekst! : (ipikkaadress ?? "")
            return Place(name: street, address: omavalitsus, latitude: lat, longitude: lon)
        }
    }
}
