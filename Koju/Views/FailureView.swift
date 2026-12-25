import SwiftUI

struct FailureView: View {
    var failure: GoHomeModel.Failure
    var home: Place?
    @ObservedObject private var model = GoHomeModel.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                DoodleView(doodle: .clumsy, height: 220)
                    .padding(.top, 20)
                Text(title)
                    .font(.kojuTitle)
                    .foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 16)

                if failure == .locationDenied {
                    Button {
                        openURL(URL(string: UIApplication.openSettingsURLString)!)
                    } label: {
                        Label("Luba asukoht seadetes", systemImage: "location.fill")
                    }
                    .buttonStyle(.primary)
                } else {
                    Button {
                        model.start()
                    } label: {
                        Label("Proovi uuesti", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.primary)
                }

                if let home {
                    EscapeButtons(home: home)
                }
            }
            .padding(.horizontal, 20)
        }
        .background(Color.paper)
    }

    private var title: LocalizedStringKey {
        switch failure {
        case .locationDenied: "Koju vajab sinu asukohta"
        case .locationUnavailable: "Ei leidnud sinu asukohta"
        case .network: "Internet ei tööta"
        }
    }
}
