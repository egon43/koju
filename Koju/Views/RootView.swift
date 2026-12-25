import SwiftUI

struct RootView: View {
    @ObservedObject private var destinationStore = DestinationStore.shared
    @Environment(\.scenePhase) private var scenePhase
    /// A destination offered by a link or QR code (e.g. a hotel), waiting for one confirmation.
    @State private var offeredPlace: Place?
    @AppStorage(AppLanguage.storageKey, store: SharedDefaults.store) private var language = AppLanguage.system.rawValue

    private var locale: Locale { (AppLanguage(rawValue: language) ?? .system).locale }

    var body: some View {
        Group {
            if destinationStore.destination == nil {
                NavigationStack {
                    SetupHomeView()
                }
            } else {
                MainView()
            }
        }
        .onOpenURL(perform: handle)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { TripGuide.shared.refresh() }
        }
        .sheet(item: $offeredPlace) { place in
            ConfirmDestinationView(place: place) {
                destinationStore.destination = place
                offeredPlace = nil
                GoHomeModel.shared.reset()
            }
            .presentationDetents([.large])
            .environment(\.locale, locale)
        }
        .environment(\.locale, locale)
    }

    private func handle(_ url: URL) {
        switch DeepLink(url: url) {
        case .goHome:
            if destinationStore.destination != nil { GoHomeModel.shared.start() }
        case .setDestination(let place):
            offeredPlace = place
        case nil:
            break
        }
    }
}

/// koju://go — start the route search (widget, Action Button shortcut).
/// koju://seadista?lat=59.437&lon=24.745&nimi=Hotel%20Telegraaf — set a destination, e.g. from a hotel's QR code.
enum DeepLink: Equatable {
    case goHome
    case setDestination(Place)

    init?(url: URL) {
        guard url.scheme == AppURL.scheme else { return nil }
        switch url.host() {
        case "go":
            self = .goHome
        case "seadista", "set":
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ names: String...) -> String? {
                items.first { names.contains($0.name) }?.value
            }
            guard let lat = value("lat").flatMap(Double.init),
                  let lon = value("lon").flatMap(Double.init),
                  (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
            let name = value("nimi", "name")?.trimmingCharacters(in: .whitespacesAndNewlines)
            self = .setDestination(Place(
                name: String((name?.isEmpty == false ? name! : localized("Uus sihtkoht")).prefix(80)),
                latitude: lat,
                longitude: lon
            ))
        default:
            return nil
        }
    }
}

extension Place: Identifiable {
    var id: String { "\(latitude),\(longitude),\(name)" }
}

/// The one confirmation we can't skip: a QR code must not silently change where someone is sent.
private struct ConfirmDestinationView: View {
    var place: Place
    var onConfirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DoodleView(doodle: .unboxing, height: 120)
            Eyebrow(text: "Uus sihtkoht")
            Text(place.name)
                .font(.kojuTitle)
                .foregroundStyle(Color.ink)
            Text("Suur nupp juhatab sind edaspidi siia.")
                .font(.kojuBody)
                .foregroundStyle(Color.inkSecondary)
            Spacer()
            Button {
                onConfirm()
            } label: {
                Label("Jah, see on minu sihtkoht", systemImage: "checkmark")
            }
            .buttonStyle(.primary)
            Button("Ei") { dismiss() }
                .buttonStyle(.secondary)
        }
        .padding(24)
        .background(Color.paper)
    }
}
