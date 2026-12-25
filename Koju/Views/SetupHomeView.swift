import SwiftUI

/// The only question the app ever asks: where do you want to go?
struct SetupHomeView: View {
    var onSaved: () -> Void = {}

    @ObservedObject private var destinationStore = DestinationStore.shared
    @State private var query = ""
    @StateObject private var search = PlaceSearch()
    /// The row being looked up after a tap.
    @State private var resolvingID: UUID?
    @State private var isLocating = false
    @State private var locationFailed = false
    @State private var locationProvider = LocationProvider()
    @FocusState private var fieldFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DoodleView(doodle: .readingSide, height: 170)
                    .padding(.horizontal, 30)
                Text("Kuhu tahad jõuda?")
                    .font(.kojuTitle)
                    .foregroundStyle(Color.ink)
                Text("Kodu, hotell või mõni muu koht. Seda küsitakse ainult üks kord.")
                    .font(.kojuBody)
                    .foregroundStyle(Color.inkSecondary)
                    .padding(.bottom, 8)

                HStack(spacing: 12) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.inkSecondary)
                    TextField("Nt Kosmos kino või Ehitajate tee 5", text: $query)
                        .font(.kojuSubheadline)
                        .foregroundStyle(Color.ink)
                }
                    .padding(.horizontal, 20)
                    .frame(minHeight: 64)
                    .background(Capsule().fill(Color.surface))
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($fieldFocused)

                ForEach(search.suggestions) { suggestion in
                    Button {
                        choose(suggestion)
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "mappin")
                                .font(.system(size: 18, weight: .semibold))
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Color.paper))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(suggestion.title)
                                    .font(.kojuButton)
                                if !suggestion.subtitle.isEmpty {
                                    Text(suggestion.subtitle)
                                        .font(.kojuLabel)
                                        .foregroundStyle(Color.inkSecondary)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            Spacer()
                            if resolvingID == suggestion.id {
                                ProgressView()
                            } else {
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 16, weight: .bold))
                            }
                        }
                        .foregroundStyle(Color.ink)
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.surface))
                    }
                    .buttonStyle(.plain)
                    .disabled(resolvingID != nil)
                }

                Text("või")
                    .font(.kojuLabel)
                    .textCase(.uppercase)
                    .foregroundStyle(Color.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)

                Button {
                    useCurrentLocation()
                } label: {
                    if isLocating {
                        ProgressView().tint(Color.onInk)
                    } else {
                        Label("Olen praegu seal", systemImage: "location.fill")
                    }
                }
                .buttonStyle(.primary)
                .disabled(isLocating)

                if locationFailed {
                    Text("Asukohta ei õnnestunud leida. Kirjuta aadress.")
                        .font(.kojuBody)
                        .foregroundStyle(Color.ink)
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
        }
        .background(Color.paper)
        .onChange(of: query) { _, text in
            search.update(text)
        }
        #if DEBUG
        // `-searchQuery "Kosmos kino"` prefills the search, for simulator testing.
        .onAppear {
            if let prefill = UserDefaults.standard.string(forKey: "searchQuery") { query = prefill }
        }
        #endif
    }

    private func choose(_ suggestion: PlaceSuggestion) {
        resolvingID = suggestion.id
        Task {
            defer { resolvingID = nil }
            if let place = try? await search.resolve(suggestion) {
                save(place)
            }
        }
    }

    private func save(_ place: Place) {
        fieldFocused = false
        destinationStore.destination = place
        onSaved()
    }

    private func useCurrentLocation() {
        isLocating = true
        locationFailed = false
        Task {
            defer { isLocating = false }
            do {
                let location = try await locationProvider.currentLocation()
                save(Place(
                    name: localized("Minu sihtkoht"),
                    latitude: location.coordinate.latitude,
                    longitude: location.coordinate.longitude
                ))
            } catch {
                locationFailed = true
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject private var destinationStore = DestinationStore.shared
    @AppStorage(AppLanguage.storageKey, store: SharedDefaults.store) private var language = AppLanguage.system.rawValue
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Eyebrow(text: "Sihtkoht")
                    NavigationLink {
                        SetupHomeView(onSaved: { dismiss() })
                    } label: {
                        SettingsRow(
                            title: destinationStore.destination?.name ?? "",
                            trailing: Text("Muuda").font(.kojuButton).foregroundStyle(Color.inkSecondary)
                        )
                    }
                    .buttonStyle(.plain)

                    Eyebrow(text: "Keel")
                        .padding(.top, 20)
                    ForEach(AppLanguage.allCases) { option in
                        Button {
                            language = option.rawValue
                            WidgetReloader.reload()
                        } label: {
                            SettingsRow(
                                title: option.nativeName,
                                trailing: Image(systemName: language == option.rawValue ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 24, weight: .medium))
                                    .foregroundStyle(language == option.rawValue ? Color.ink : Color.surfaceStrong)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(language == option.rawValue ? .isSelected : [])
                    }

                    // Required attribution for the timetable and map data.
                    Eyebrow(text: "Andmeallikad")
                        .padding(.top, 20)
                    ExternalLink(title: "Transitous", url: "https://transitous.org/sources/")
                    ExternalLink(title: "© OpenStreetMap", url: "https://www.openstreetmap.org/copyright")

                    Eyebrow(text: "Privaatsus")
                        .padding(.top, 20)
                    ExternalLink(title: localized("Privaatsuspoliitika"), url: "https://giffi.ee/koju/privacy")
                }
                .padding(20)
            }
            .background(Color.paper)
            .navigationTitle(Text("Seaded"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Valmis") { dismiss() }
                        .font(.kojuButton)
                }
            }
        }
        // Switch instantly, without restarting the app.
        .environment(\.locale, (AppLanguage(rawValue: language) ?? .system).locale)
    }
}

private struct ExternalLink: View {
    var title: String
    var url: String

    var body: some View {
        Link(destination: URL(string: url)!) {
            SettingsRow(
                title: title,
                trailing: Image(systemName: "arrow.up.right")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.inkSecondary)
            )
        }
    }
}

private struct SettingsRow<Trailing: View>: View {
    var title: String
    var trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.kojuButton)
                .foregroundStyle(Color.ink)
                .lineLimit(2)
            Spacer()
            trailing
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 64)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.surface))
        .contentShape(Rectangle())
    }
}

#Preview {
    NavigationStack { SetupHomeView() }
}
