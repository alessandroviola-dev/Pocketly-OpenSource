import Foundation
import SwiftData

struct MonthlySavingsMonth: Identifiable {
    let year: Int
    let month: Int
    let snapshot: MonthlySnapshot?
    let openingTotalBalance: Decimal?
    let closingOrCurrentBalance: Decimal?
    let savedAmount: Decimal?
    let incomeTotal: Decimal?
    let expenseTotal: Decimal?
    let isClosed: Bool
    let isCurrentMonth: Bool

    var id: String { MonthlySnapshot.periodKey(year: year, month: month) }
}

struct AnnualSavingsSummary {
    let year: Int
    let months: [MonthlySavingsMonth]
    let totalSaved: Decimal
    let monthlyAverage: Decimal
    let bestMonth: MonthlySavingsMonth?
    let worstMonth: MonthlySavingsMonth?
}

@MainActor
struct MonthlySnapshotService {
    var calendar: Calendar = .current

    func reconcile(in context: ModelContext, date: Date = .now) throws {
        do {
            try stage(in: context, date: date)
            if context.hasChanges { try context.save() }
        } catch {
            context.rollback()
            throw error
        }
    }

    // Reconcile inside the caller's transaction. Never mutate wallets or reallocate goals.
    func stage(in context: ModelContext, date: Date, changes: [(Date, Decimal)] = []) throws {
        let snapshots = try context.fetch(FetchDescriptor<MonthlySnapshot>())
        let current = period(date)
        let key = MonthlySnapshot.periodKey(year: current.year, month: current.month)
        let wallets = try context.fetch(FetchDescriptor<Wallet>())
        let transactions = try context.fetch(FetchDescriptor<Transaction>()).filter { !$0.isDeleted }
        let groups = Dictionary(grouping: transactions) { transaction in
            let p = period(transaction.date)
            return MonthlySnapshot.periodKey(year: p.year, month: p.month)
        }
        let deltas = changes.map { date, delta in
            let p = period(date)
            return (MonthlySnapshot.periodKey(year: p.year, month: p.month), delta)
        }
        for snapshot in snapshots where snapshot.periodKey < key {
            // Also carry corrections from a period with no snapshot. Never reinterpret
            // untouched closed months merely because the user travelled or relaunched.
            let correction = deltas.filter { $0.0 < snapshot.periodKey }.reduce(Decimal.zero) { $0 + $1.1 }
            if snapshot.isClosed && !deltas.contains(where: { $0.0 == snapshot.periodKey }) {
                if correction != 0 {
                    snapshot.openingTotalBalance = money(snapshot.openingTotalBalance + correction)
                    snapshot.closingTotalBalance = snapshot.closingTotalBalance.map { money($0 + correction) }
                    snapshot.updatedAt = date
                }
                continue
            }
            let flow = totals(groups[snapshot.periodKey] ?? [], year: snapshot.year, month: snapshot.month, through: date)
            let opening = money(snapshot.openingTotalBalance + correction)
            let balance = money(opening + flow.income - flow.expense)
            guard !snapshot.isClosed || snapshot.openingTotalBalance != opening || snapshot.closingTotalBalance != balance
                    || snapshot.incomeTotal != flow.income || snapshot.expenseTotal != flow.expense
                    || snapshot.savedAmount != balance - opening else { continue }
            snapshot.openingTotalBalance = opening
            snapshot.closingTotalBalance = balance
            snapshot.savedAmount = money(balance - snapshot.openingTotalBalance)
            snapshot.incomeTotal = money(flow.income)
            snapshot.expenseTotal = money(flow.expense)
            snapshot.isClosed = true
            snapshot.updatedAt = date
        }

        // Balance edits and archive/reopen are changes of scope, not savings.
        let flow = totals(groups[key] ?? [], year: current.year, month: current.month, through: date)
        let opening = money(totalBalance(wallets) - flow.income + flow.expense)
        if let live = snapshots.first(where: { $0.periodKey == key }) {
            guard !live.isClosed, live.openingTotalBalance != opening else { return }
            live.openingTotalBalance = opening
            live.updatedAt = date
        } else {
            context.insert(MonthlySnapshot(year: current.year, month: current.month,
                                           openingTotalBalance: opening, createdAt: date, updatedAt: date))
        }
    }

    func annualSummary(year: Int, snapshots: [MonthlySnapshot], wallets: [Wallet],
                       transactions: [Transaction], currentDate: Date = .now) -> AnnualSavingsSummary {
        let current = period(currentDate)
        let currentTotal = totalBalance(wallets)
        let months = (1...12).map { month in
            let isCurrent = current.year == year && current.month == month
            let snapshot = snapshots.first { $0.year == year && $0.month == month }
            let flow = totals(transactions, year: year, month: month, through: currentDate)
            let knownFlow = isCurrent || flow.income != 0 || flow.expense != 0
            let isClosed = snapshot?.isClosed == true
            let closing = isClosed ? snapshot?.closingTotalBalance : isCurrent && snapshot != nil ? currentTotal : nil
            let saved = isClosed ? snapshot?.savedAmount : knownFlow ? money(flow.income - flow.expense) : nil
            return MonthlySavingsMonth(year: year, month: month, snapshot: snapshot,
                                       openingTotalBalance: snapshot?.openingTotalBalance,
                                       closingOrCurrentBalance: closing, savedAmount: saved,
                                       incomeTotal: isClosed ? snapshot?.incomeTotal : knownFlow ? flow.income : nil,
                                       expenseTotal: isClosed ? snapshot?.expenseTotal : knownFlow ? flow.expense : nil,
                                       isClosed: isClosed, isCurrentMonth: isCurrent)
        }
        let measured = months.filter { $0.savedAmount != nil }
        let total = money(measured.reduce(.zero) { $0 + ($1.savedAmount ?? .zero) })
        return AnnualSavingsSummary(year: year, months: months, totalSaved: total,
                                    monthlyAverage: measured.isEmpty ? .zero : money(total / Decimal(measured.count)),
                                    bestMonth: measured.max { ($0.savedAmount ?? .zero) < ($1.savedAmount ?? .zero) },
                                    worstMonth: measured.min { ($0.savedAmount ?? .zero) < ($1.savedAmount ?? .zero) })
    }

    func availableYears(from snapshots: [MonthlySnapshot], including date: Date = .now) -> [Int] {
        Set(snapshots.map(\.year) + [period(date).year]).sorted(by: >)
    }

    private func totals(_ transactions: [Transaction], year: Int, month: Int, through date: Date)
        -> (income: Decimal, expense: Decimal) {
        let end = calendar.startOfDay(for: date)
        return transactions.reduce(into: (income: .zero, expense: .zero)) { result, transaction in
            let booked = period(transaction.date)
            guard booked.year == year, booked.month == month, calendar.startOfDay(for: transaction.date) <= end else { return }
            switch transaction.type {
            case .income: result.income += transaction.amount
            case .expense: result.expense += transaction.amount
            }
        }
    }

    private func totalBalance(_ wallets: [Wallet]) -> Decimal {
        money(wallets.filter { !$0.isArchived }.reduce(.zero) { $0 + $1.balance })
    }

    private func period(_ date: Date) -> (year: Int, month: Int) {
        (calendar.component(.year, from: date), calendar.component(.month, from: date))
    }

    private func money(_ value: Decimal) -> Decimal { BudgetCalculator.roundedMoney(value) }
}
