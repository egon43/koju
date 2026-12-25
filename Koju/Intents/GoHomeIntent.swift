import AppIntents

/// "Hey Siri, vii mind koju", Shortcuts and the iPhone Action Button.
struct GoHomeIntent: AppIntent {
    static let title: LocalizedStringResource = "Vii mind kohale"
    static let description = IntentDescription("Näitab kiireimat teed sinu sihtkohta.")
    static let openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        GoHomeModel.shared.start()
        return .result()
    }
}

struct KojuShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GoHomeIntent(),
            phrases: [
                "Vii mind \(.applicationName)",
                "\(.applicationName) vii mind kohale",
                "Take me home with \(.applicationName)",
                "Get going with \(.applicationName)",
            ],
            shortTitle: "Koju",
            systemImageName: "arrow.right.circle.fill"
        )
    }
}
