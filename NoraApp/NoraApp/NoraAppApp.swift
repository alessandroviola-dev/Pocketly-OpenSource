import SwiftUI
import SwiftData

@main
struct NoraAppApp: App {
    private let container: ModelContainer? = {
        #if DEBUG
        if PocketlyDemo.isEnabled { return PocketlyDemo.container }
        #endif
        do {
            return try ModelContainer(for: Wallet.self, Transaction.self, FixedExpense.self, FutureExpense.self,
                                      Goal.self, MonthlySnapshot.self, MacroCategory.self, SubCategory.self, AppSettings.self)
        } catch {
            WidgetSnapshotService.discardUnavailableSnapshot()
            return nil
        }
    }()

    var body: some Scene {
        WindowGroup {
            if let container {
                root.modelContainer(container)
            } else {
                ContentUnavailableView("Archivio non disponibile", systemImage: "lock.trianglebadge.exclamationmark",
                    description: Text("Sblocca il dispositivo, verifica lo spazio libero e riapri Pocketly. Non disinstallare l’app: i dati sono locali."))
                    .pocketlyScreenBackground().pocketlyTheme()
            }
        }
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if PocketlyDemo.isEnabled {
            PocketlyDemoScreen().allowsHitTesting(false)
        } else {
            ContentView().pocketlyTheme()
        }
        #else
        ContentView().pocketlyTheme()
        #endif
    }
}

#if DEBUG
private struct PocketlyDemoScreen: View {
    private var screen: String { ProcessInfo.processInfo.environment["POCKETLY_SCREEN"] ?? "home" }
    var body: some View {
        Group {
            switch screen {
            case "shortcut": HomeView().task { _ = try? await NewExpenseIntent().perform() }
            case "widgets": WidgetGallery()
            case "settings": NavigationStack { SettingsView() }
            case "stats": NavigationStack { StatisticsView() }
            case "simulator": NavigationStack { PurchaseSimulatorView() }
            case "onboarding": OnboardingView(existingSettings: nil)
            case "new": NavigationStack { NewTransactionView() }
            case "lock": LockedView(isAuthenticating: false, errorMessage: nil, buttonTitle: "Sblocca", retry: {})
            default: HomeView(isPreview: true, initialSection: HomeView.Section(rawValue: screen) ?? .home)
            }
        }.pocketlyTheme()
    }
}
#endif
