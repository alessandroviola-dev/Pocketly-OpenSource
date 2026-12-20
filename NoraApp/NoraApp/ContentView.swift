//
//  ContentView.swift
//  NoraApp
//
//  Created by Alessandro Viola on 16/05/26.
//

import SwiftUI
import SwiftData

private enum AppLockState {
    case locked
    case authenticating
    case unlocked
    case failed
}

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]
    @Query private var wallets: [Wallet]
    @Query private var goals: [Goal]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \FixedExpense.createdAt, order: .reverse) private var fixedExpenses: [FixedExpense]
    @Query(sort: \FutureExpense.expectedDate) private var futureExpenses: [FutureExpense]

    @State private var lockState: AppLockState = .locked
    @State private var shouldAuthenticateWhenActive = false
    @State private var authenticationAttempt = UUID()
    @State private var maintenanceError: String?
    @State private var needsWidgetRecovery = true

    private let authService = BiometricAuthService()

    private var appSettings: AppSettings? {
        settings.first
    }

    private var requiresAuthentication: Bool {
        appSettings?.onboardingCompleted == true && appSettings?.faceIDEnabled == true
    }

    private var authenticationStateKey: String {
        let id = appSettings?.id.uuidString ?? "none"
        let completed = appSettings?.onboardingCompleted == true
        let enabled = appSettings?.faceIDEnabled == true
        return "\(id)-\(completed)-\(enabled)"
    }

    private var isAuthenticating: Bool {
        lockState == .authenticating
    }

    private var plannedPostingStateKey: String {
        [
            authenticationStateKey,
            "\(appSettings?.updatedAt.timeIntervalSinceReferenceDate ?? 0)",
            goals.map { "\($0.id):\($0.updatedAt.timeIntervalSinceReferenceDate)" }.joined(separator: "|"),
            "\(lockState)",
            "\(scenePhase)",
            wallets.map { "\($0.id.uuidString):\($0.balance):\($0.updatedAt.timeIntervalSinceReferenceDate)" }.joined(separator: "|"),
            transactions.map { "\($0.id.uuidString):\($0.updatedAt.timeIntervalSinceReferenceDate)" }.joined(separator: "|"),
            fixedExpenses.map { "\($0.id.uuidString):\($0.updatedAt.timeIntervalSinceReferenceDate)" }.joined(separator: "|"),
            futureExpenses.map { "\($0.id.uuidString):\($0.updatedAt.timeIntervalSinceReferenceDate):\($0.status.rawValue)" }.joined(separator: "|")
        ].joined(separator: "::")
    }

    private var errorMessage: String? {
        lockState == .failed ? "Autenticazione non riuscita. Riprova." : nil
    }

    var body: some View {
        Group {
            if appSettings?.onboardingCompleted == true {
                if requiresAuthentication && lockState != .unlocked {
                    LockedView(
                        isAuthenticating: isAuthenticating,
                        errorMessage: errorMessage,
                        buttonTitle: lockState == .failed ? "Riprova" : "Sblocca",
                        retry: retryAuthentication
                    )
                } else {
                    HomeView()
                }
            } else {
                OnboardingView(existingSettings: appSettings)
            }
        }
        .background { ScenePrivacyShield().allowsHitTesting(false) }
        .accessibilityHidden(scenePhase != .active)
        .overlay {
            if scenePhase != .active { Color(uiColor: .systemBackground).ignoresSafeArea() }
        }
        .task(id: authenticationStateKey) {
            await syncAuthenticationState()
        }
        .task(id: plannedPostingStateKey) {
            postDuePlannedExpensesIfNeeded()
        }
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            if !CalendarEventService().retryRemovals() {
                maintenanceError = "Alcuni eventi non sono stati rimossi. Verifica l’accesso completo e controlla gli eventi in Calendario."
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            handleScenePhase(newPhase)
        }
        .onReceive(NotificationCenter.default.publisher(for: .pocketlyCalendarCleanupFailed)) { _ in
            maintenanceError = "Reset locale riuscito. Controlla gli eventi residui in Calendario."
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            postDuePlannedExpensesIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            postDuePlannedExpensesIfNeeded()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification)) { _ in
            needsWidgetRecovery = true
            postDuePlannedExpensesIfNeeded()
        }
        .alert("Aggiornamento dati non riuscito", isPresented: Binding(
            get: { maintenanceError != nil }, set: { if !$0 { maintenanceError = nil } }
        )) {
            Button("OK", role: .cancel) { maintenanceError = nil }
        } message: {
            Text(maintenanceError ?? "")
        }
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        if phase != .active { needsWidgetRecovery = true }
        guard requiresAuthentication else {
            return
        }

        switch phase {
        case .active:
            guard shouldAuthenticateWhenActive else {
                return
            }

            shouldAuthenticateWhenActive = false
            lockState = .locked
            Task {
                await authenticate()
            }

        case .inactive:
            if lockState != .authenticating {
                lockState = .locked
                shouldAuthenticateWhenActive = true
            }

        case .background:
            authenticationAttempt = UUID()
            lockState = .locked
            shouldAuthenticateWhenActive = true

        @unknown default:
            if lockState != .authenticating {
                lockState = .locked
                shouldAuthenticateWhenActive = true
            }
        }
    }

    private func syncAuthenticationState() async {
        authenticationAttempt = UUID()
        guard appSettings?.onboardingCompleted == true else {
            lockState = .locked
            shouldAuthenticateWhenActive = false
            return
        }

        guard requiresAuthentication else {
            lockState = .unlocked
            shouldAuthenticateWhenActive = false
            return
        }

        lockState = .locked
        shouldAuthenticateWhenActive = false
        await authenticate()
    }

    private func retryAuthentication() {
        Task {
            await authenticate()
        }
    }

    private func authenticate() async {
        guard scenePhase == .active else {
            shouldAuthenticateWhenActive = true
            return
        }
        guard requiresAuthentication, lockState != .authenticating else {
            return
        }

        let attempt = UUID()
        authenticationAttempt = attempt
        lockState = .authenticating

        let success = await authService.authenticate()
        guard authenticationAttempt == attempt, !Task.isCancelled else { return }

        guard requiresAuthentication else {
            lockState = .unlocked
            return
        }

        guard !shouldAuthenticateWhenActive else {
            lockState = .locked
            return
        }

        lockState = success ? .unlocked : .failed
    }

    private func postDuePlannedExpensesIfNeeded() {
        guard
            appSettings?.onboardingCompleted == true,
            !requiresAuthentication || lockState == .unlocked,
            scenePhase == .active,
            UIApplication.shared.isProtectedDataAvailable,
            let firstUseDate = appSettings?.createdAt
        else {
            return
        }

        do {
            try PlannedExpensePostingService.postDueExpenses(
                modelContext: modelContext,
                wallets: wallets,
                fixedExpenses: fixedExpenses,
                futureExpenses: futureExpenses,
                firstUseDate: firstUseDate
            )
            // Read the committed transactions: @Query can still lag an automatic posting.
            let currentTransactions = try modelContext.fetch(FetchDescriptor<Transaction>())
            if WidgetSnapshotService.refresh(wallets: wallets, transactions: currentTransactions, fixedExpenses: fixedExpenses,
                                             futureExpenses: futureExpenses, goals: goals, settings: settings,
                                             recoverTimeline: needsWidgetRecovery) {
                needsWidgetRecovery = false
            }
        } catch {
            WidgetSnapshotService.discardUnavailableSnapshot()
            maintenanceError = "Non è stato possibile aggiornare le spese previste. Pocketly riproverà alla prossima apertura."
            return
        }

        // A failure reconciling historical reports must not prevent today's widget from recovering.
        do {
            try MonthlySnapshotService().reconcile(in: modelContext)
        } catch {
            maintenanceError = "Non è stato possibile aggiornare le spese previste o lo storico. Pocketly riproverà alla prossima apertura."
        }
    }
}
