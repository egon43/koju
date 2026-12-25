import SwiftUI

/// A countdown only as wide as its digits.
///
/// Timer text takes all the width it can get, and `.fixedSize()` on it leaves the whole widget or
/// Live Activity blank. So hidden digits set the width and the timer is drawn on top of them.
struct Countdown: View {
    var until: Date

    private var template: String {
        switch until.timeIntervalSinceNow {
        case 3600...: "0:00:00"
        case 600...: "00:00"
        default: "0:00"
        }
    }

    var body: some View {
        Text(verbatim: template)
            .hidden()
            .overlay {
                Text(timerInterval: Date.now...max(until, .now), countsDown: true)
                    .multilineTextAlignment(.center)
                    .lineLimit(1)
            }
            .monospacedDigit()
    }
}
