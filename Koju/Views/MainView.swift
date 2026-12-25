import SwiftUI

struct MainView: View {
    @ObservedObject private var model = GoHomeModel.shared
    @ObservedObject private var destinationStore = DestinationStore.shared
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.paper)
                .toolbar { toolbar }
                .sheet(isPresented: $showSettings) {
                    SettingsView()
                }
                #if DEBUG
                // `-goHome` presses the button on launch, for simulator testing.
                .onAppear {
                    if ProcessInfo.processInfo.arguments.contains("-goHome") { model.start() }
                }
                #endif
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model.state {
        case .idle:
            KojuButton(destination: destinationStore.destination) {
                model.start()
            }
        case .searching:
            VStack(spacing: 24) {
                DoodleView(doodle: .running, height: 220)
                    .padding(.horizontal, 40)
                ProgressView()
                    .controlSize(.large)
                Text("Otsin teed…")
                    .font(.kojuHeadline)
                    .foregroundStyle(Color.ink)
            }
        case .result(let result):
            if let home = destinationStore.destination {
                ResultView(result: result, home: home)
            }
        case .failed(let failure):
            FailureView(failure: failure, home: destinationStore.destination)
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if model.state == .idle {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .foregroundStyle(Color.ink)
                }
                .accessibilityLabel(Text("Seaded"))
            }
        } else if model.state != .searching {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    model.reset()
                } label: {
                    Image(systemName: "chevron.left")
                        .foregroundStyle(Color.ink)
                }
                .accessibilityLabel(Text("Tagasi"))
            }
        }
    }
}

/// The home screen: a friendly animated doodle, and one button within thumb reach.
struct KojuButton: View {
    var destination: Place?
    var action: () -> Void
    @State private var tapCount = 0

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 12)
            WalkingDoodle()
                .padding(.horizontal, 24)
            Spacer(minLength: 24)

            Button {
                tapCount += 1
                action()
            } label: {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(destination?.name ?? "")
                            .font(.kojuHeadline)
                            .lineLimit(2)
                            .minimumScaleFactor(0.7)
                        if let address = destination?.address {
                            Text(address)
                                .font(.kojuLabel)
                                .foregroundStyle(Color.onInk.opacity(0.65))
                                .lineLimit(1)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "arrow.right")
                        .font(.system(size: 24, weight: .bold))
                        .frame(width: 56, height: 56)
                        .foregroundStyle(Color.ink)
                        .background(Circle().fill(Color.onInk))
                }
                .foregroundStyle(Color.onInk)
                .padding(.leading, 28)
                .padding(.trailing, 16)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, minHeight: 96)
                .background(RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Color.ink))
                .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
            }
            .buttonStyle(PressableStyle())
            .sensoryFeedback(.impact(weight: .heavy), trigger: tapCount)
            .accessibilityLabel(Text("Vii mind kohale"))
            .accessibilityValue(Text(destination?.name ?? ""))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

/// A person strolling in place: a gentle step bounce and sway. Still when Reduce Motion is on.
private struct WalkingDoodle: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Step: CaseIterable {
        case down, up

        var offset: CGFloat { self == .up ? -10 : 0 }
        var tilt: Double { self == .up ? 2 : -1.5 }
        var shadowScale: CGFloat { self == .up ? 0.85 : 1 }
    }

    var body: some View {
        Group {
            if reduceMotion {
                figure(.down)
            } else {
                PhaseAnimator(Step.allCases) { step in
                    figure(step)
                } animation: { _ in
                    .easeInOut(duration: 0.45)
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func figure(_ step: Step) -> some View {
        VStack(spacing: -6) {
            DoodleView(doodle: .strolling, height: 300)
                .rotationEffect(.degrees(step.tilt), anchor: .bottom)
                .offset(y: step.offset)
            Ellipse()
                .fill(Color.black.opacity(0.08))
                .frame(width: 180, height: 14)
                .scaleEffect(step.shadowScale)
        }
    }
}

private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

#Preview {
    MainView()
}
