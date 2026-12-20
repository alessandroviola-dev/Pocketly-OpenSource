import Foundation
import SwiftData

@main
@MainActor
struct PocketlyRegression {
    enum CheckFailure: Error { case failed(String) }

    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        func day(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day))!
        }
        var checks = 0
        func check(_ condition: Bool, _ message: String) throws {
            checks += 1
            if !condition { throw CheckFailure.failed(message) }
        }

        let store = try ModelContainer(for: Wallet.self, Transaction.self, FixedExpense.self,
                                       FutureExpense.self, Goal.self, MonthlySnapshot.self,
                                       MacroCategory.self, SubCategory.self, AppSettings.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = store.mainContext
        let wallet = Wallet(name: "Demo", kind: .mainAccount, balance: 1000, createdAt: day(1, 1))
        context.insert(wallet)
        try context.save()
        let now = day(2, 28)
        let month = MonthlySnapshotService(calendar: calendar)
        try month.reconcile(in: context, date: day(2, 1))

        func transactions() throws -> [Transaction] { try context.fetch(FetchDescriptor<Transaction>()) }
        func budget() throws -> BudgetCalculationResult {
            BudgetCalculator.calculate(BudgetCalculationInput(calculationDate: now, wallets: [wallet],
                transactions: try transactions(), fixedExpenses: [], futureExpenses: [], goals: [], calendar: calendar))
        }

        let before = try budget()
        try ManualTransactionService.save(type: .expense, amount: 20, date: now, wallet: wallet,
                                          macroCategory: nil, subCategory: nil, note: nil,
                                          context: context, now: now, calendar: calendar)
        let after = try budget()
        try check(after.remainingAvailableBudget == before.remainingAvailableBudget - 20, "€20 expense must reduce budget only once")
        try check(after.monthlySpendingLimit == before.monthlySpendingLimit, "Monthly limit stays unchanged after a free expense")
        try check(after.freeUnplannedExpensesInCurrentPeriod == 20, "Month-to-date expense remains visible")

        do {
            try ManualTransactionService.save(type: .income, amount: 200, date: day(3, 1), wallet: wallet,
                                              macroCategory: nil, subCategory: nil, note: nil,
                                              context: context, now: now, calendar: calendar)
            throw CheckFailure.failed("Future income mutated the balance")
        } catch ManualTransactionService.Failure.futureDate { }
        try check(wallet.balance == 980, "Future manual entry must not change balance")

        let expense = FixedExpense(name: "Fine mese", amount: 100, expectedDayOfMonth: 31,
                                   wallet: wallet, createdAt: day(1, 2), updatedAt: day(2, 10))
        let resumed = FixedExpense(name: "Riattivata dopo la scadenza", amount: 999, expectedDayOfMonth: 5,
                                   wallet: wallet, createdAt: day(1, 1), updatedAt: day(2, 10))
        context.insert(expense)
        context.insert(resumed)
        try context.save()
        for _ in 0..<2 {
            try PlannedExpensePostingService.postDueExpenses(modelContext: context, wallets: [wallet],
                fixedExpenses: [expense, resumed], futureExpenses: [], firstUseDate: day(1, 1), now: now, calendar: calendar)
        }
        let booked = try transactions()
        try check(booked.count == 2 && wallet.balance == 880, "No retroactive or duplicate fixed debits")
        guard let automatic = booked.first(where: { $0.linkedFixedExpense?.id == expense.id }) else {
            throw CheckFailure.failed("Missing end-of-month posting")
        }
        try check(automatic.date == now, "Day 31 clamps to the last day of February")
        do {
            try ManualTransactionService.save(existing: automatic, type: .income, amount: 100, date: now,
                                              wallet: wallet, macroCategory: nil, subCategory: nil, note: nil,
                                              context: context, now: now, calendar: calendar)
            throw CheckFailure.failed("Automatic movement was edited")
        } catch ManualTransactionService.Failure.automatic { }
        do {
            try ManualTransactionService.delete(automatic, context: context)
            throw CheckFailure.failed("Automatic movement was deleted")
        } catch ManualTransactionService.Failure.automatic { }
        try check(wallet.balance == 880, "Rejected operations leave the wallet unchanged")

        try month.reconcile(in: context, date: day(3, 1))
        try month.reconcile(in: context, date: day(3, 1))
        let snapshots = try context.fetch(FetchDescriptor<MonthlySnapshot>())
        try check(snapshots.count == 2, "One snapshot per period")
        try check(snapshots.first { $0.month == 2 }?.closingTotalBalance == 880, "Closed month counts only its booked moves")
        try check(snapshots.first { $0.month == 3 }?.isClosed == false, "Do not close the live month")

        try check(DecimalInputParser.validatedAmount(from: "12,34") == Decimal(string: "12.34"), "Comma decimals")
        try check(DecimalInputParser.validatedAmount(from: "1,234") == nil, "Reject ambiguous separators")
        try check(DecimalInputParser.validatedAmount(from: "-12,34") == Decimal(string: "-12.34"), "Do not silently remove the minus sign")
        try check(DecimalInputParser.validatedAmount(from: "15€", emptyIsZero: true) == nil, "Invalid is not zero")
        try check(DecimalInputParser.validatedAmount(from: "", emptyIsZero: true) == .zero, "Optional empty amounts default to zero explicitly")
        for privacy in [false, true] {
            var accessedFinancialData = false
            let snapshot = NoraWidgetSnapshot.make(updated: now, themeRGB: 0x1477E1, privacy: privacy) {
                accessedFinancialData = true
                return NoraWidgetSnapshot.example.summary!
            }
            let encoded = try JSONEncoder().encode(snapshot)
            let restored = try JSONDecoder().decode(NoraWidgetSnapshot.self, from: encoded)
            try check(restored == snapshot && restored.themeRGB == 0x1477E1, "Widget theme survives encoding")
            try check(accessedFinancialData == !privacy, "Private widgets never request balances")
            try check((restored.summary == nil) == privacy, "Only explicit widget privacy hides balances")
            try check(!restored.isCurrent(at: day(3, 1), calendar: calendar), "Previous budget must be dated")
        }
        var rome = calendar
        rome.timeZone = TimeZone(identifier: "Europe/Rome")!
        let dst = rome.date(from: DateComponents(year: 2026, month: 3, day: 29))!
        let makeSample: (Date, Bool) -> NoraWidgetSnapshot = { date, privacy in
            .make(updated: date, themeRGB: 0xD61740, privacy: privacy, calendar: rome) { NoraWidgetSnapshot.example.summary! }
        }
        let valid = makeSample(dst, false)
        let reopenedAt = dst.addingTimeInterval(3600)
        let reopened = makeSample(reopenedAt, false)
        let midnight = dst.addingTimeInterval(23 * 3600)
        try check(!reopened.matchesStored(nil, at: reopenedAt, calendar: rome), "Missing file needs a write")
        try check(!reopened.matchesStored(makeSample(dst.addingTimeInterval(-3600), false), at: reopenedAt, calendar: rome), "Stale file needs a write even for unchanged amounts")
        try check(reopened.matchesStored(valid, at: reopenedAt, calendar: rome), "Valid unchanged file does not need a rewrite")
        try check(valid.visible(at: reopenedAt, consent: true, calendar: rome).summary != nil, "Show current opt-in data")
        try check(valid.visible(at: reopenedAt, consent: false, calendar: rome).summary == nil, "Revoked consent hides existing file")
        try check(!makeSample(reopenedAt, true).matchesStored(valid, at: reopenedAt, calendar: rome), "Private payload replaces stored visible data")
        try check(valid.expiry(at: reopenedAt, calendar: rome) == midnight, "Spring DST day expires at local midnight after 23 hours")
        try check(valid.visible(at: midnight, consent: true, calendar: rome).summary == nil, "At midnight never show yesterday's data")
        try check(reopened.visible(at: dst, consent: true, calendar: rome).summary == nil, "Reject future data after clock correction")
        try check(valid.visible(at: reopenedAt, consent: true, calendar: calendar).summary == nil, "Recalculate for another time zone even on the same day")
        let legacy = NoraWidgetSnapshot(updated: dst, calendarContext: nil, themeRGB: valid.themeRGB,
                                        configured: true, summary: valid.summary)
        let decodedLegacy = try JSONDecoder().decode(NoraWidgetSnapshot.self, from: JSONEncoder().encode(legacy))
        try check(decodedLegacy.visible(at: reopenedAt, consent: true, calendar: rome).summary == nil, "Unknown calendar context is stale")
        let tick = ContinuousClock.now
        try check(NoraWidgetSnapshot.shouldRequestRecovery(lastRequest: nil, now: tick), "Cold reopen can request a timeline even without a rewrite")
        try check(!NoraWidgetSnapshot.shouldRequestRecovery(lastRequest: tick, now: tick + .seconds(59)), "Rapid repeated reopen is throttled")
        try check(NoraWidgetSnapshot.shouldRequestRecovery(lastRequest: tick, now: tick + .seconds(60)), "Later reopen can recover a fallback timeline")
        let feb = snapshots.first { $0.month == 2 }!
        let mar = snapshots.first { $0.month == 3 }!
        let manual = booked.first { $0.linkedFixedExpense == nil }!
        let march = day(3, 5)
        func record(_ item: Transaction?, _ type: TransactionType, _ amount: Decimal, _ date: Date) throws {
            try ManualTransactionService.save(existing: item, type: type, amount: amount, date: date,
                wallet: wallet, macroCategory: nil, subCategory: nil, note: nil, context: context, now: march, calendar: calendar)
        }
        try record(manual, .expense, 40, now)
        try check(wallet.balance == 860 && feb.expenseTotal == 140 && feb.closingTotalBalance == 860, "Closed edit")
        try check(mar.openingTotalBalance == 860 && feb.savedAmount == -140, "Carry without a second debit")
        try record(manual, .income, 10, march)
        try check(wallet.balance == 910 && feb.expenseTotal == 100 && mar.openingTotalBalance == 900, "Move across months")
        try record(manual, .income, 10, now)
        try check(feb.incomeTotal == 10 && mar.openingTotalBalance == 910, "Move back")
        try ManualTransactionService.delete(manual, context: context, now: march, calendar: calendar)
        try check(feb.incomeTotal == 0 && wallet.balance == 900 && mar.openingTotalBalance == 900, "Closed deletion")
        try record(nil, .expense, 5, day(2, 1))
        try check(wallet.balance == 895 && feb.expenseTotal == 105 && mar.openingTotalBalance == 895, "Backdated insert")
        wallet.balance = 800
        try month.reconcile(in: context, date: march)
        try check(mar.openingTotalBalance == 800 && feb.closingTotalBalance == 895, "Correction is not a flow")
        wallet.isArchived = true
        try month.reconcile(in: context, date: march)
        try check(mar.openingTotalBalance == 0 && feb.expenseTotal == 105, "Archive retains flows")
        wallet.isArchived = false
        try month.reconcile(in: context, date: march)
        try check(mar.openingTotalBalance == 800, "Reopen")
        let summary = month.annualSummary(year: 2026, snapshots: snapshots, wallets: [wallet], transactions: try transactions(), currentDate: march)
        try check(summary.totalSaved == -105 && summary.months[2].savedAmount == 0, "Annual conservation")
        func reserved(_ rule: FixedExpense, first: Date) throws -> Decimal {
            BudgetCalculator.calculate(.init(calculationDate: now, wallets: [wallet], transactions: try transactions(),
                fixedExpenses: [rule], futureExpenses: [], goals: [], firstUseDate: first, calendar: calendar)).totalFixedExpenses
        }
        try check(try reserved(resumed, first: day(1, 1)) == 0, "No first-month phantom reserve")
        resumed.updatedAt = day(1, 1)
        try check(try reserved(resumed, first: day(2, 6)) == 0, "First use after due")
        try check(try reserved(resumed, first: day(2, 5)) == 999, "First use on due")
        resumed.status = .paused
        try check(try reserved(resumed, first: day(1, 1)) == 0, "Pause releases reserve")
        resumed.status = .active
        resumed.lastPaidDate = now
        try check(try reserved(resumed, first: day(1, 1)) == 0, "Manual settlement")
        let gaps = RecurringSchedule.gaps(expense, transactions: try transactions(), firstUse: day(1, 1), now: day(5, 1), calendar: calendar)
        try check(gaps == [day(1, 1),day(3, 1),day(4, 1)], "Missing months without linked debits")
        for zone in ["Europe/Rome", "America/Los_Angeles", "Pacific/Kiritimati"] {
            var local = calendar
            local.timeZone = TimeZone(identifier: zone)!
            for year in [2026, 2028] {
                let february = local.date(from: DateComponents(year: year, month: 2, day: 1))!
                for requested in 28...31 {
                    let due = RecurringSchedule.monthlyDueDate(day: requested, inMonthOf: february, calendar: local)!
                    try check(local.component(.day, from: due) == min(requested, year == 2028 ? 29 : 28), "Leap clamp")
                    let event = CalendarSafety.next(day: requested, now: february, calendar: local)!
                    try check(local.isDate(event, inSameDayAs: due) && local.component(.hour, from: event) == 9, "Calendar consistency")
                }
            }
        }
        let once = FutureExpense(name: "Example", amount: 11, expectedDate: day(2, 7), wallet: wallet)
        let cancelled = FutureExpense(name: "Cancelled", amount: 100, expectedDate: now, wallet: wallet, status: .cancelled)
        context.insert(once); context.insert(cancelled)
        for _ in 0..<3 {
            try PlannedExpensePostingService.postDueExpenses(modelContext: context, wallets: [wallet], fixedExpenses: [],
                futureExpenses: [once, cancelled], firstUseDate: day(1, 1), now: march, calendar: calendar)
        }
        try check(once.paidTransaction?.date == march && wallet.balance == 789 && cancelled.paidTransaction == nil, "One-off exactly once")
        let jan = calendar.date(from: DateComponents(year: 2027, month: 1, day: 1))!
        try month.reconcile(in: context, date: jan)
        try check(mar.isClosed && mar.closingTotalBalance == 789, "Year rollover")
        try month.reconcile(in: context, date: jan)
        try check(try context.fetchCount(FetchDescriptor<MonthlySnapshot>()) == 3, "No invented periods")
        try check(AppSettings().widgetPrivacyEnabled, "Hidden by default")
        let sample = NoraWidgetSnapshot.example
        try check(sample.visible(at: sample.updated, consent: false).summary == nil, "No legacy disclosure")
        try check(sample.visible(at: sample.updated, consent: true).summary != nil, "Informed opt-in")
        try check(sample.visible(at: sample.updated.addingTimeInterval(86400), consent: true).summary == nil, "Expire payload")
        try check(sample.visible(at: sample.updated.addingTimeInterval(-60), consent: true).summary == nil, "Future clock")
        try check(!CalendarSafety.owned(title: "Personal", notes: CalendarSafety.marker), "Unrelated event")
        try check(!CalendarSafety.owned(title: "Pocketly — Demo", notes: nil), "Missing marker")
        try check(CalendarSafety.owned(title: "Pocketly — Demo", notes: CalendarSafety.marker), "Legacy ownership")
        let gapRule = FixedExpense(name: "Example", amount: 25, expectedDayOfMonth: 31,
                                   wallet: wallet, createdAt: day(1, 1), updatedAt: day(1, 1))
        context.insert(gapRule)
        func launch() throws {
            try PlannedExpensePostingService.postDueExpenses(modelContext: context, wallets: [wallet], fixedExpenses: [gapRule],
                futureExpenses: [], firstUseDate: day(1, 1), now: day(4, 30), calendar: calendar)
        }
        wallet.isArchived = true
        try launch()
        try check(wallet.balance == 789, "Archived account is not charged")
        wallet.isArchived = false
        try launch(); try launch()
        try check(wallet.balance == 764 && gapRule.lastPaidDate == day(4, 30), "Only current due after missed quarter")
        try check(try transactions().filter { $0.linkedFixedExpense?.id == gapRule.id }.count == 1, "Reopen and relaunch do not backfill")
        try check(RecurringSchedule.monthlyDueDate(day: 32, inMonthOf: march, calendar: calendar) == nil, "Bad day rejected")
        try check(RecurringSchedule.monthlyDueDate(day: 31, inMonthOf: day(4, 2), calendar: calendar) == day(4, 30), "April clamp")
        let delayed = CalendarSafety.next(day: 31, now: day(12, 31).addingTimeInterval(36000), calendar: calendar)
        try check(delayed == calendar.date(byAdding: .day, value: 30, to: jan)?.addingTimeInterval(32400), "Next year reminder")
        var cleaned = false
        do {
            try LocalReset.run(in: context, clearWidget: { false }) { _, _ in cleaned = true }
            throw CheckFailure.failed("Failed clear must block reset")
        } catch LocalReset.Failure.widget {}
        try check(try context.fetchCount(FetchDescriptor<Wallet>()) == 1 && !cleaned, "Widget failure preserves store")
        enum Injected: Error { case save }
        do {
            try LocalReset.run(in: context, clearWidget: { true }, save: { _ in throw Injected.save }) { _, _ in cleaned = true }
            throw CheckFailure.failed("Reset accepted failed save")
        } catch Injected.save {}
        try check(try context.fetchCount(FetchDescriptor<Wallet>()) == 1 && !cleaned, "Failure rolls back, no OS deletion")
        try LocalReset.run(in: context, clearWidget: { true }) { _, _ in cleaned = true }
        try check(try transactions().isEmpty && cleaned, "Synthetic reset")
        try check(try context.fetchCount(FetchDescriptor<MonthlySnapshot>()) == 0, "Reset clears history")
        print("Pocketly regression checks passed: \(checks)")
    }
}
