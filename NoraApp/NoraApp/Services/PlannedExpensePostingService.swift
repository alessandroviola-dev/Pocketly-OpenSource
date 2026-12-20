import Foundation
import SwiftData

enum RecurringSchedule {
    static func due(_ rule: FixedExpense, in date: Date, firstUse: Date?, calendar: Calendar) -> Date? {
        let effective = max(firstUse ?? rule.createdAt, max(rule.createdAt, rule.updatedAt))
        guard let day = rule.expectedDayOfMonth,
              let due = monthlyDueDate(day: day, inMonthOf: date, calendar: calendar),
              due >= calendar.startOfDay(for: effective) else { return nil }
        return due
    }

    static func monthlyDueDate(day: Int, inMonthOf date: Date, calendar: Calendar) -> Date? {
        guard (1...31).contains(day), let days = calendar.range(of: .day, in: .month, for: date) else { return nil }
        var components = calendar.dateComponents([.era, .year, .month], from: date)
        components.day = min(day, days.count)
        return calendar.date(from: components).map { calendar.startOfDay(for: $0) }
    }

    // Prior definitions and pauses are unknown. Flag gaps, never infer an amount owed.
    static func gaps(_ rule: FixedExpense, transactions: [Transaction], firstUse: Date?, now: Date,
                     calendar: Calendar = .current) -> [Date] {
        guard rule.status == .active, let day = rule.expectedDayOfMonth,
              let current = calendar.dateInterval(of: .month, for: now)?.start else { return [] }
        let start = calendar.startOfDay(for: max(firstUse ?? rule.createdAt, rule.createdAt))
        let paid = Set(transactions.filter { $0.linkedFixedExpense?.id == rule.id }
            .compactMap { calendar.dateInterval(of: .month, for: $0.date)?.start })
        var result: [Date] = []
        var cursor = calendar.dateInterval(of: .month, for: start)?.start ?? current
        while cursor < current {
            if let due = monthlyDueDate(day: day, inMonthOf: cursor, calendar: calendar), due >= start,
               !paid.contains(cursor), !rule.isPaid(inMonthOf: cursor, calendar: calendar) { result.append(cursor) }
            guard let next = calendar.date(byAdding: .month, value: 1, to: cursor), next > cursor else { break }
            cursor = next
        }
        return result
    }
}

@MainActor
enum PlannedExpensePostingService {
    static func postDueExpenses(
        modelContext: ModelContext,
        wallets: [Wallet],
        fixedExpenses: [FixedExpense],
        futureExpenses: [FutureExpense],
        firstUseDate: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) throws {
        let activeWalletIDs = Set(wallets.filter { !$0.isArchived }.map(\.id))
        let transactions = try modelContext.fetch(FetchDescriptor<Transaction>())
        let today = calendar.startOfDay(for: now)
        var didChange = false

        for expense in fixedExpenses {
            // No historical backfill: the current definition does not describe previous months.
            guard expense.status == .active, expense.frequency == .monthly, expense.amount > .zero,
                  let wallet = expense.wallet, activeWalletIDs.contains(wallet.id),
                  let due = RecurringSchedule.due(expense, in: now, firstUse: firstUseDate, calendar: calendar),
                  due <= today,
                  !expense.isPaid(inMonthOf: now, calendar: calendar),
                  !transactions.contains(where: {
                      $0.linkedFixedExpense?.id == expense.id && calendar.isDate($0.date, equalTo: now, toGranularity: .month)
                  }) else { continue }

            _ = post(amount: expense.amount, date: due, wallet: wallet, macroCategory: expense.macroCategory,
                     subCategory: expense.subCategory, note: "Spesa fissa automatica: \(expense.name)",
                     fixed: expense, now: now, context: modelContext)
            expense.lastPaidDate = due
            expense.updatedAt = now
            didChange = true
        }

        for expense in futureExpenses {
            let due = calendar.startOfDay(for: expense.expectedDate)
            guard expense.status == .planned, expense.amount > .zero,
                  due >= calendar.startOfDay(for: firstUseDate), due <= today,
                  let wallet = expense.wallet, activeWalletIDs.contains(wallet.id),
                  expense.paidTransaction == nil,
                  !transactions.contains(where: { $0.linkedFutureExpense?.id == expense.id }) else { continue }

            // Overdue one-offs are recognised in the current period rather than rewriting a closed period.
            let date = calendar.isDate(due, equalTo: now, toGranularity: .month) ? due : today
            expense.paidTransaction = post(amount: expense.amount, date: date, wallet: wallet,
                                           macroCategory: expense.macroCategory, subCategory: expense.subCategory,
                                           note: "Spesa prevista automatica: \(expense.name)", future: expense,
                                           now: now, context: modelContext)
            expense.status = .paid
            expense.updatedAt = now
            didChange = true
        }

        guard didChange else { return }
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private static func post(
        amount: Decimal, date: Date, wallet: Wallet, macroCategory: MacroCategory?, subCategory: SubCategory?,
        note: String, fixed: FixedExpense? = nil, future: FutureExpense? = nil,
        now: Date, context: ModelContext
    ) -> Transaction {
        let transaction = Transaction(type: .expense, amount: amount, date: date, wallet: wallet,
                                      macroCategory: macroCategory, subCategory: subCategory, note: note,
                                      linkedFutureExpense: future, linkedFixedExpense: fixed,
                                      createdAt: now, updatedAt: now)
        TransactionBalanceService.apply(type: .expense, amount: amount, to: wallet, at: now)
        context.insert(transaction)
        return transaction
    }
}
