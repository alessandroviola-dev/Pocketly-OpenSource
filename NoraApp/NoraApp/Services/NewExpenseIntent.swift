import AppIntents
import Observation

/// Hold a cold-launch request in memory until the authenticated UI becomes active.
@MainActor @Observable
final class ExpenseShortcut {
    static let shared = ExpenseShortcut()
    var pending = false
}

struct NewExpenseIntent: AppIntent {
    static let title: LocalizedStringResource = "Nuova spesa"
    static let description = IntentDescription("Apri Pocketly per inserire una nuova uscita.")
    static var supportedModes: IntentModes { .foreground(.immediate) }
    static var authenticationPolicy: IntentAuthenticationPolicy { .requiresAuthentication }

    @MainActor
    func perform() async throws -> some IntentResult {
        ExpenseShortcut.shared.pending = true
        return .result()
    }
}

struct PocketlyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NewExpenseIntent(), phrases: [
            "Nuova spesa su \(.applicationName)",
            "Aggiungi una spesa su \(.applicationName)"
        ], shortTitle: "Nuova spesa", systemImageName: "minus.circle.fill")
    }
}
