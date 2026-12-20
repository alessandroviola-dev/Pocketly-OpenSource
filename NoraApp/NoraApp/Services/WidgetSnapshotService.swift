import Foundation
import WidgetKit

@MainActor
enum WidgetSnapshotService {
    private static var lastReload: ContinuousClock.Instant?

    private static func reload() {
        lastReload = .now
        WidgetCenter.shared.reloadTimelines(ofKind: NoraWidgetConstants.widgetKind)
    }

    @discardableResult
    static func refresh(wallets: [Wallet], transactions: [Transaction], fixedExpenses: [FixedExpense],
                        futureExpenses: [FutureExpense], goals: [Goal], settings: [AppSettings],
                        date: Date = .now, calendar: Calendar = .current, recoverTimeline: Bool = false) -> Bool {
        guard let preferences = settings.first, preferences.onboardingCompleted else { return false }
        let snapshot = NoraWidgetSnapshot.make(updated: date, themeRGB: PocketlyTheme.shared.palette.rgb,
                                               privacy: preferences.widgetPrivacyEnabled || !NoraWidgetSnapshotStore.consent,
                                               calendar: calendar) {
            let budget = BudgetCalculator.calculate(BudgetCalculationInput(
                calculationDate: date, wallets: wallets, transactions: transactions, fixedExpenses: fixedExpenses,
                futureExpenses: futureExpenses, goals: goals, minimumThreshold: preferences.minimumThreshold,
                firstUseDate: preferences.createdAt, calendar: calendar
            ))
            return .init(daily: MoneyFormatter.string(budget.displayDailyBudget),
                            remaining: MoneyFormatter.string(budget.remainingAvailableBudget),
                            spent: MoneyFormatter.string(budget.freeUnplannedExpensesInCurrentPeriod),
                            limit: MoneyFormatter.string(max(.zero, budget.monthlySpendingLimit)),
                            progress: budget.budgetProgress, days: budget.remainingDaysInMonth,
                            firstBalance: WalletOrderService.sortedActiveWallets(wallets).first.map { MoneyFormatter.string($0.balance) })
        }
        if snapshot.matchesStored(NoraWidgetSnapshotStore.loadStored(), at: date, calendar: calendar) {
            // WidgetKit can have a fallback timeline even when the file is unchanged and readable now.
            if snapshot.summary != nil, recoverTimeline,
               NoraWidgetSnapshot.shouldRequestRecovery(lastRequest: lastReload, now: .now) {
                reload()
            }
            return true
        }
        defer { reload() }
        do {
            try NoraWidgetSnapshotStore.save(snapshot)
            return true
        } catch { return false }
    }

    static func discardUnavailableSnapshot() {
        // A temporary SwiftData open failure is not a user decision to revoke widget consent.
        try? NoraWidgetSnapshotStore.discardSnapshot()
        reload()
    }

    @discardableResult
    static func clear() -> Bool {
        defer { reload() }
        do {
            try NoraWidgetSnapshotStore.clear()
            return true
        } catch { return false }
    }
}
