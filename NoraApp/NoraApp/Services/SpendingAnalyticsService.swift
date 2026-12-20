//
//  SpendingAnalyticsService.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Foundation

struct CategorySpendingSummary: Identifiable {
    let id: String
    let name: String
    let amount: Decimal
    let percentage: Decimal
    let previousAmount: Decimal
    let difference: Decimal
    let percentageChange: Decimal?
    let isNewSpending: Bool
}

struct MonthlySpendingSummary {
    let year: Int
    let month: Int
    let total: Decimal
    let previousTotal: Decimal
    let totalDifference: Decimal
    let totalPercentageChange: Decimal?
    let isNewSpending: Bool
    let categories: [CategorySpendingSummary]
    let topTransactions: [Transaction]

    var topCategory: CategorySpendingSummary? {
        categories.first
    }
}

struct MonthlyCategoryTrend: Identifiable {
    let month: Int
    let amount: Decimal

    var id: Int {
        month
    }
}

@MainActor
enum SpendingAnalyticsService {
    static let uncategorizedName = "Senza categoria"

    static func monthlySummary(
        year: Int,
        month: Int,
        transactions: [Transaction],
        fixedExpenses: [FixedExpense] = [],
        futureExpenses: [FutureExpense] = [],
        asOf date: Date = .now,
        calendar: Calendar = .current
    ) -> MonthlySpendingSummary {
        let currentTransactions = expenseTransactions(
            transactions,
            year: year,
            month: month,
            calendar: calendar
        )
        let currentCommitments = commitmentTotalsByCategory(
            year: year,
            month: month,
            transactions: transactions,
            fixedExpenses: fixedExpenses,
            futureExpenses: futureExpenses,
            asOf: date,
            calendar: calendar
        )
        let previousPeriod = previousMonth(year: year, month: month)
        let previousTransactions = expenseTransactions(
            transactions,
            year: previousPeriod.year,
            month: previousPeriod.month,
            calendar: calendar
        )
        let previousCommitments = commitmentTotalsByCategory(
            year: previousPeriod.year,
            month: previousPeriod.month,
            transactions: transactions,
            fixedExpenses: fixedExpenses,
            futureExpenses: futureExpenses,
            asOf: date,
            calendar: calendar
        )

        let currentByCategory = mergedTotals(totalsByCategory(currentTransactions), currentCommitments)
        let previousByCategory = mergedTotals(totalsByCategory(previousTransactions), previousCommitments)
        let total = rounded(currentByCategory.values.reduce(.zero, +))
        let previousTotal = rounded(previousByCategory.values.reduce(.zero, +))

        let categories = currentByCategory
            .map { name, amount in
                let roundedAmount = rounded(amount)
                let previousAmount = rounded(previousByCategory[name] ?? .zero)
                let difference = rounded(roundedAmount - previousAmount)
                return CategorySpendingSummary(
                    id: name,
                    name: name,
                    amount: roundedAmount,
                    percentage: percentage(part: roundedAmount, total: total),
                    previousAmount: previousAmount,
                    difference: difference,
                    percentageChange: percentageChange(current: roundedAmount, previous: previousAmount),
                    isNewSpending: previousAmount == .zero && roundedAmount > .zero
                )
            }
            .sorted {
                if $0.amount != $1.amount {
                    return $0.amount > $1.amount
                }

                return $0.name < $1.name
            }

        return MonthlySpendingSummary(
            year: year,
            month: month,
            total: total,
            previousTotal: previousTotal,
            totalDifference: rounded(total - previousTotal),
            totalPercentageChange: percentageChange(current: total, previous: previousTotal),
            isNewSpending: previousTotal == .zero && total > .zero,
            categories: categories,
            topTransactions: currentTransactions.sorted { $0.amount > $1.amount }
        )
    }

    static func annualTotal(
        year: Int,
        transactions: [Transaction],
        fixedExpenses: [FixedExpense] = [],
        futureExpenses: [FutureExpense] = [],
        asOf date: Date = .now,
        calendar: Calendar = .current
    ) -> Decimal {
        rounded(
            (1...12).reduce(.zero) { total, month in
                let transactionTotal = expenseTransactions(
                    transactions,
                    year: year,
                    month: month,
                    calendar: calendar
                )
                .reduce(.zero) { $0 + $1.amount }
                let commitmentTotal = commitmentTotalsByCategory(
                    year: year,
                    month: month,
                    transactions: transactions,
                    fixedExpenses: fixedExpenses,
                    futureExpenses: futureExpenses,
                    asOf: date,
                    calendar: calendar
                )
                .values
                .reduce(.zero, +)

                return total + transactionTotal + commitmentTotal
            }
        )
    }

    static func availableCategoryNames(
        year: Int,
        transactions: [Transaction],
        fixedExpenses: [FixedExpense] = [],
        futureExpenses: [FutureExpense] = [],
        asOf date: Date = .now,
        calendar: Calendar = .current
    ) -> [String] {
        let transactionNames = expenseTransactions(transactions, year: year, calendar: calendar)
            .map(categoryName)
        let commitmentNames = (1...12).flatMap { month in
            commitmentTotalsByCategory(
                year: year,
                month: month,
                transactions: transactions,
                fixedExpenses: fixedExpenses,
                futureExpenses: futureExpenses,
                asOf: date,
                calendar: calendar
            )
            .keys
        }
        let names = Set(transactionNames + commitmentNames)
        return names.sorted()
    }

    static func annualTrend(
        year: Int,
        categoryName: String,
        transactions: [Transaction],
        fixedExpenses: [FixedExpense] = [],
        futureExpenses: [FutureExpense] = [],
        firstUseDate: Date? = nil,
        asOf date: Date = .now,
        calendar: Calendar = .current
    ) -> [MonthlyCategoryTrend] {
        annualTrendMonths(
            year: year,
            firstUseDate: firstUseDate,
            asOf: date,
            calendar: calendar
        )
        .map { month in
            let amount = expenseTransactions(
                transactions,
                year: year,
                month: month,
                calendar: calendar
            )
            .filter { self.categoryName(for: $0) == categoryName }
            .reduce(Decimal.zero) { $0 + $1.amount }
            let commitmentAmount = commitmentTotalsByCategory(
                year: year,
                month: month,
                transactions: transactions,
                fixedExpenses: fixedExpenses,
                futureExpenses: futureExpenses,
                asOf: date,
                calendar: calendar
            )[categoryName] ?? .zero

            return MonthlyCategoryTrend(month: month, amount: rounded(amount + commitmentAmount))
        }
    }

    static func monthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        return formatter.monthSymbols[max(0, min(month - 1, 11))].capitalized
    }

    static func shortMonthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        return formatter.shortMonthSymbols[max(0, min(month - 1, 11))].capitalized
    }

    static func percentageString(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    static func categoryName(for transaction: Transaction) -> String {
        if let macroCategory = transaction.macroCategory {
            return macroCategory.name
        }

        if let subCategory = transaction.subCategory {
            return subCategory.macroCategory.name
        }

        return uncategorizedName
    }

    private static func expenseTransactions(
        _ transactions: [Transaction],
        year: Int,
        calendar: Calendar
    ) -> [Transaction] {
        transactions.filter {
            $0.type == .expense
                && calendar.component(.year, from: $0.date) == year
        }
    }

    private static func expenseTransactions(
        _ transactions: [Transaction],
        year: Int,
        month: Int,
        calendar: Calendar
    ) -> [Transaction] {
        transactions.filter {
            $0.type == .expense
                && calendar.component(.year, from: $0.date) == year
                && calendar.component(.month, from: $0.date) == month
        }
    }

    private static func totalsByCategory(_ transactions: [Transaction]) -> [String: Decimal] {
        transactions.reduce(into: [:]) { totals, transaction in
            let name = categoryName(for: transaction)
            totals[name, default: .zero] += transaction.amount
        }
    }

    private static func commitmentTotalsByCategory(
        year: Int,
        month: Int,
        transactions: [Transaction],
        fixedExpenses: [FixedExpense],
        futureExpenses: [FutureExpense],
        asOf date: Date,
        calendar: Calendar
    ) -> [String: Decimal] {
        var totals: [String: Decimal] = [:]

        fixedExpenses
            .filter {
                $0.status == .active
                    && $0.frequency == .monthly
                    && $0.amount > .zero
                    && !hasLinkedFixedExpenseTransaction(
                        for: $0,
                        year: year,
                        month: month,
                        transactions: transactions,
                        calendar: calendar
                    )
            }
            .forEach {
                totals[categoryName(macroCategory: $0.macroCategory, subCategory: $0.subCategory), default: .zero] += $0.amount
            }

        futureExpenses
            .filter {
                $0.status != .cancelled
                    && $0.amount > .zero
                    && $0.paidTransaction == nil
                    && isFutureExpenseCountable($0, year: year, month: month, asOf: date, calendar: calendar)
                    && !hasLinkedFutureExpenseTransaction(for: $0, transactions: transactions)
            }
            .forEach {
                totals[categoryName(macroCategory: $0.macroCategory, subCategory: $0.subCategory), default: .zero] += $0.amount
            }

        return totals
    }

    private static func isFutureExpenseCountable(
        _ futureExpense: FutureExpense,
        year: Int,
        month: Int,
        asOf date: Date,
        calendar: Calendar
    ) -> Bool {
        calendar.component(.year, from: futureExpense.expectedDate) == year
            && calendar.component(.month, from: futureExpense.expectedDate) == month
            && calendar.startOfDay(for: futureExpense.expectedDate) <= calendar.startOfDay(for: date)
    }

    private static func hasLinkedFixedExpenseTransaction(
        for fixedExpense: FixedExpense,
        year: Int,
        month: Int,
        transactions: [Transaction],
        calendar: Calendar
    ) -> Bool {
        transactions.contains {
            $0.type == .expense
                && $0.linkedFixedExpense?.id == fixedExpense.id
                && calendar.component(.year, from: $0.date) == year
                && calendar.component(.month, from: $0.date) == month
        }
    }

    private static func hasLinkedFutureExpenseTransaction(
        for futureExpense: FutureExpense,
        transactions: [Transaction]
    ) -> Bool {
        transactions.contains {
            $0.type == .expense
                && $0.linkedFutureExpense?.id == futureExpense.id
        }
    }

    private static func categoryName(
        macroCategory: MacroCategory?,
        subCategory: SubCategory?
    ) -> String {
        if let macroCategory {
            return macroCategory.name
        }

        if let subCategory {
            return subCategory.macroCategory.name
        }

        return uncategorizedName
    }

    private static func mergedTotals(
        _ lhs: [String: Decimal],
        _ rhs: [String: Decimal]
    ) -> [String: Decimal] {
        rhs.reduce(into: lhs) { totals, item in
            totals[item.key, default: .zero] += item.value
        }
    }

    private static func previousMonth(year: Int, month: Int) -> (year: Int, month: Int) {
        if month == 1 {
            return (year - 1, 12)
        }

        return (year, month - 1)
    }

    private static func annualTrendMonths(
        year: Int,
        firstUseDate: Date?,
        asOf date: Date,
        calendar: Calendar
    ) -> [Int] {
        let currentYear = calendar.component(.year, from: date)
        guard year <= currentYear else {
            return []
        }

        let currentMonth = calendar.component(.month, from: date)
        let startYear = firstUseDate.map { calendar.component(.year, from: $0) } ?? year
        let startMonth = firstUseDate.map { calendar.component(.month, from: $0) } ?? 1

        guard year >= startYear else {
            return []
        }

        let lowerBound = year == startYear ? startMonth : 1
        let upperBound = year == currentYear ? currentMonth : 12

        guard lowerBound <= upperBound else {
            return []
        }

        return Array(lowerBound...upperBound)
    }

    private static func percentage(part: Decimal, total: Decimal) -> Decimal {
        guard total > .zero else {
            return .zero
        }

        return rounded(part / total * Decimal(100))
    }

    private static func percentageChange(current: Decimal, previous: Decimal) -> Decimal? {
        guard previous > .zero else {
            return nil
        }

        return rounded((current - previous) / previous * Decimal(100))
    }

    private static func rounded(_ value: Decimal) -> Decimal {
        BudgetCalculator.roundedMoney(value)
    }
}
