import SwiftUI

/// Hand-drawn illustrations (Open Doodles, CC0) to make the app feel friendly.
/// Decorative only, so hidden from VoiceOver.
enum Doodle: String {
    case readingSide = "ReadingSide"
    case running = "Running"
    case strolling = "Strolling"
    case laying = "Laying"
    case meditating = "Meditating"
    case clumsy = "Clumsy"
    case unboxing = "Unboxing"
}

struct DoodleView: View {
    var doodle: Doodle
    var height: CGFloat = 200

    var body: some View {
        Image(doodle.rawValue)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: height)
            .accessibilityHidden(true)
    }
}
