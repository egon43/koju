import ActivityKit
import SwiftUI
import WidgetKit

/// Lock screen + Dynamic Island while travelling: which bus, when it leaves, where to get off.
struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .environment(\.locale, AppLanguage.current.locale)
                .activityBackgroundTint(Color.surface)
                .activitySystemActionForegroundColor(Color.ink)
                .widgetURL(AppURL.go)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    if let ride = state.ride {
                        LineBadge(ride: ride, palette: .island)
                    } else {
                        Image(systemName: "figure.walk").font(.title2)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 0) {
                        Text("Kohal")
                            .font(.koju(Typeface.medium, 12))
                            .foregroundStyle(.secondary)
                        Text(state.arrival, style: .time)
                            .font(.koju(Typeface.bold, 17))
                    }
                    .environment(\.locale, AppLanguage.current.locale)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    RideSummary(state: state, palette: .island)
                        .environment(\.locale, AppLanguage.current.locale)
                }
            } compactLeading: {
                if let ride = state.ride {
                    HStack(spacing: 4) {
                        Image(systemName: ride.mode.symbol)
                        Text(ride.line).font(.koju(Typeface.bold, 15))
                    }
                } else {
                    Image(systemName: "house.fill")
                }
            } compactTrailing: {
                if let ride = state.ride, ride.departure > .now {
                    Text(timerInterval: Date.now...ride.departure, countsDown: true)
                        .monospacedDigit()
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: 52)
                } else {
                    Text(state.arrival, style: .time)
                }
            } minimal: {
                Image(systemName: "house.fill")
            }
        }
    }
}

/// The lock screen card is white; the Dynamic Island is always black.
private struct ActivityPalette {
    var foreground: Color
    var secondary: Color
    var badgeBackground: Color
    var badgeForeground: Color
    /// Yellow text reads well on black but not on white, so the white card puts the countdown on a yellow pill.
    var countdownOnPill: Bool

    static let lockScreen = ActivityPalette(
        foreground: .ink, secondary: .inkSecondary, badgeBackground: .ink, badgeForeground: .onInk,
        countdownOnPill: true
    )
    static let island = ActivityPalette(
        foreground: .white, secondary: .white.opacity(0.6), badgeBackground: .white, badgeForeground: .ink,
        countdownOnPill: false
    )
}

private struct LockScreenView: View {
    var state: TripActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                if let ride = state.ride {
                    LineBadge(ride: ride, palette: .lockScreen)
                } else {
                    Label("Kõnni kohale", systemImage: "figure.walk")
                        .font(.koju(Typeface.bold, 20))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("KOHAL")
                        .font(.koju(Typeface.medium, 11))
                        .foregroundStyle(Color.inkSecondary)
                    Text(state.arrival, style: .time)
                        .font(.koju(Typeface.bold, 20))
                }
            }
            RideSummary(state: state, palette: .lockScreen)
        }
        .foregroundStyle(Color.ink)
        .padding(16)
    }
}

private struct RideSummary: View {
    var state: TripActivityAttributes.ContentState
    var palette: ActivityPalette

    var body: some View {
        if let ride = state.ride {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    if ride.departure > .now {
                        Text("Väljub")
                        Countdown(until: ride.departure)
                            .foregroundStyle(palette.countdownOnPill ? Color.onPrimary : Color.primary)
                            .padding(.horizontal, palette.countdownOnPill ? 8 : 0)
                            .padding(.vertical, palette.countdownOnPill ? 2 : 0)
                            .background {
                                if palette.countdownOnPill {
                                    Capsule().fill(Color.primary)
                                }
                            }
                        Text("·")
                        Text(ride.fromStop).lineLimit(1)
                    } else {
                        Text("Sõidad · \(ride.stopCount) peatust")
                    }
                }
                .font(.koju(Typeface.semibold, 16))

                HStack(spacing: 6) {
                    Text("VÄLJU")
                        .font(.koju(Typeface.medium, 12))
                        .foregroundStyle(palette.secondary)
                    Text(ride.toStop)
                        .font(.koju(Typeface.bold, 18))
                        .lineLimit(1)
                    if state.ridesAfter > 0 {
                        Text("· siis ümberistumine")
                            .font(.koju(Typeface.medium, 14))
                            .foregroundStyle(palette.secondary)
                    }
                }
            }
            .foregroundStyle(palette.foreground)
        } else {
            Text("Viimane jupp: kõnni kohale.")
                .font(.koju(Typeface.semibold, 16))
                .foregroundStyle(palette.foreground)
        }
    }
}

private struct LineBadge: View {
    var ride: RideStep
    var palette: ActivityPalette

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: ride.mode.symbol)
                .font(.system(size: 18, weight: .semibold))
            Text(ride.line)
                .font(.koju(Typeface.bold, 20))
                .foregroundStyle(palette.badgeForeground)
                .padding(.horizontal, 8)
                .padding(.vertical, 2)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(palette.badgeBackground))
            Text("→ \(ride.headsign)")
                .font(.koju(Typeface.semibold, 17))
                .lineLimit(1)
        }
        .foregroundStyle(palette.foreground)
    }
}
