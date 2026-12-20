//
//  BudgetCalculator.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation

struct BudgetCalculationInput {
    let calculationDate: Date
    let wallets: [Wallet]
    let transactions: [Transaction]
    let fixedExpenses: [FixedExpense]
    let futureExpenses: [FutureExpense]
    let goals: [Goal]
    let minimumThreshold: Decimal
    let firstUseDate: Date?
    let calendar: Calendar

    init(
        calculationDate: Date = .now,
        wallets: [Wallet],
        transactions: [Transaction] = [],
        fixedExpenses: [FixedExpense],
        futureExpenses: [FutureExpense],
        goals: [Goal],
        minimumThreshold: Decimal = .zero,
        firstUseDate: Date? = nil,
        calendar: Calendar = .current
    ) {
        self.calculationDate = calculationDate
        self.wallets = wallets
        self.transactions = transactions
        self.fixedExpenses = fixedExpenses
        self.futureExpenses = futureExpenses
        self.goals = goals
        self.minimumThreshold = minimumThreshold
        self.firstUseDate = firstUseDate
        self.calendar = calendar
    }
}

struct BudgetCalculationResult: Equatable {
    let totalReal: Decimal
    let liquidityAboveThreshold: Decimal
    let totalFixedExpenses: Decimal
    let totalFutureExpenses: Decimal
    let totalGoalContributions: Decimal
    let totalCommitments: Decimal
    let plannedCommitments: Decimal
    let monthlySpendingLimit: Decimal
    let freeUnplannedExpensesInCurrentPeriod: Decimal
    let remainingAvailableBudget: Decimal
    let remainingDaysInMonth: Int
    let dailyBudget: Decimal
    let displayDailyBudget: Decimal
    let weeklyIndicativeBudget: Decimal
    let monthlyRemainingBudget: Decimal
    let budgetProgress: Double
    let shortfall: Decimal
}

enum BudgetCalculator {
    static func calculate(_ input: BudgetCalculationInput) -> BudgetCalculationResult {
        let totalReal = roundedMoney(totalRealBalance(from: input.wallets))
        let liquidityAboveThreshold = roundedMoney(totalReal - input.minimumThreshold)
        let totalFixedExpenses = roundedMoney(
            monthlyFixedExpenseCommitments(
                input.fixedExpenses,
                firstUseDate: input.firstUseDate,
                transactions: input.transactions,
                on: input.calculationDate,
                calendar: input.calendar
            )
        )
        let totalFutureExpenses = roundedMoney(
            protectedFutureExpenses(
                input.futureExpenses,
                transactions: input.transactions
            )
        )
        let totalGoalContributions = roundedMoney(
            activeGoalContributions(
                input.goals,
                on: input.calculationDate,
                calendar: input.calendar
            )
        )
        let plannedCommitments = roundedMoney(
            totalFixedExpenses + totalFutureExpenses + totalGoalContributions
        )
        let totalCommitments = roundedMoney(input.minimumThreshold + plannedCommitments)
        // Wallet balances already include posted movements. Add spending back only
        // to reconstruct the monthly limit shown alongside the month-to-date total.
        let remainingAvailableBudget = roundedMoney(liquidityAboveThreshold - plannedCommitments)
        let freeUnplannedExpensesInCurrentPeriod = roundedMoney(
            freeUnplannedExpenses(
                input.transactions,
                activeWalletIDs: Set(input.wallets.filter { !$0.isArchived }.map(\.id)),
                on: input.calculationDate,
                calendar: input.calendar
            )
        )
        let monthlySpendingLimit = roundedMoney(remainingAvailableBudget + freeUnplannedExpensesInCurrentPeriod)
        let remainingDaysInMonth = remainingDaysInMonth(
            from: input.calculationDate,
            calendar: input.calendar
        )
        let dailyBudget = roundedMoney(
            remainingAvailableBudget / Decimal(remainingDaysInMonth)
        )
        let displayDailyBudget = max(dailyBudget, .zero)
        let weeklyIndicativeBudget = roundedMoney(dailyBudget * Decimal(7))
        let shortfall = remainingAvailableBudget < .zero
            ? roundedMoney(abs(remainingAvailableBudget))
            : .zero
        let budgetProgress = progress(
            spent: freeUnplannedExpensesInCurrentPeriod,
            limit: monthlySpendingLimit
        )

        return BudgetCalculationResult(
            totalReal: totalReal,
            liquidityAboveThreshold: liquidityAboveThreshold,
            totalFixedExpenses: totalFixedExpenses,
            totalFutureExpenses: totalFutureExpenses,
            totalGoalContributions: totalGoalContributions,
            totalCommitments: totalCommitments,
            plannedCommitments: plannedCommitments,
            monthlySpendingLimit: monthlySpendingLimit,
            freeUnplannedExpensesInCurrentPeriod: freeUnplannedExpensesInCurrentPeriod,
            remainingAvailableBudget: remainingAvailableBudget,
            remainingDaysInMonth: remainingDaysInMonth,
            dailyBudget: dailyBudget,
            displayDailyBudget: displayDailyBudget,
            weeklyIndicativeBudget: weeklyIndicativeBudget,
            monthlyRemainingBudget: remainingAvailableBudget,
            budgetProgress: budgetProgress,
            shortfall: shortfall
        )
    }

    static func remainingDaysInMonth(from date: Date, calendar: Calendar = .current) -> Int {
        guard let dayRange = calendar.range(of: .day, in: .month, for: date) else {
            return 1
        }

        let currentDay = calendar.component(.day, from: date)
        return max((dayRange.count - currentDay) + 1, 1)
    }

    static func roundedMoney(_ value: Decimal) -> Decimal {
        var input = value
        var output = Decimal()
        NSDecimalRound(&output, &input, 2, .bankers)
        return output
    }

    private static func totalRealBalance(from wallets: [Wallet]) -> Decimal {
        wallets
            .filter { !$0.isArchived }
            .reduce(.zero) { $0 + $1.balance }
    }

    private static func monthlyFixedExpenseCommitments(
        _ fixedExpenses: [FixedExpense],
        firstUseDate: Date?,
        transactions: [Transaction],
        on date: Date,
        calendar: Calendar
    ) -> Decimal {
        fixedExpenses
            .filter { fixedExpense in
                fixedExpense.status == .active
                && fixedExpense.frequency == .monthly
                && fixedExpense.amount > .zero
                && !fixedExpense.isPaid(inMonthOf: date, calendar: calendar)
                && (fixedExpense.expectedDayOfMonth == nil || RecurringSchedule.due(fixedExpense, in: date, firstUse: firstUseDate, calendar: calendar) != nil)
                && !hasLinkedFixedExpenseTransaction(
                    for: fixedExpense,
                    in: transactions,
                    on: date,
                    calendar: calendar
                )
            }
            .reduce(.zero) { $0 + $1.amount }
    }

    private static func protectedFutureExpenses(
        _ futureExpenses: [FutureExpense],
        transactions: [Transaction]
    ) -> Decimal {
        futureExpenses
            .filter { futureExpense in
                futureExpense.status == .planned
                && futureExpense.amount > .zero
                && futureExpense.paidTransaction == nil
                && !hasLinkedFutureExpenseTransaction(for: futureExpense, in: transactions)
            }
            .reduce(.zero) { $0 + $1.amount }
    }

    private static func hasLinkedFixedExpenseTransaction(
        for fixedExpense: FixedExpense,
        in transactions: [Transaction],
        on date: Date,
        calendar: Calendar
    ) -> Bool {
        transactions.contains { transaction in
            guard
                transaction.type == .expense,
                transaction.linkedFixedExpense?.id == fixedExpense.id
            else {
                return false
            }

            return calendar.component(.year, from: transaction.date) == calendar.component(.year, from: date)
                && calendar.component(.month, from: transaction.date) == calendar.component(.month, from: date)
        }
    }

    private static func hasLinkedFutureExpenseTransaction(
        for futureExpense: FutureExpense,
        in transactions: [Transaction]
    ) -> Bool {
        transactions.contains { transaction in
            transaction.type == .expense
                && transaction.linkedFutureExpense?.id == futureExpense.id
        }
    }

    private static func freeUnplannedExpenses(
        _ transactions: [Transaction],
        activeWalletIDs: Set<UUID>,
        on date: Date,
        calendar: Calendar
    ) -> Decimal {
        transactions
            .filter { transaction in
                transaction.type == .expense
                && transaction.amount > .zero
                && transaction.linkedFixedExpense == nil
                && transaction.linkedFutureExpense == nil
                && transaction.wallet.map { activeWalletIDs.contains($0.id) } == true
                && calendar.startOfDay(for: transaction.date) <= calendar.startOfDay(for: date)
                && isSameMonth(transaction.date, as: date, calendar: calendar)
            }
            .reduce(.zero) { $0 + $1.amount }
    }

    private static func isSameMonth(_ lhs: Date, as rhs: Date, calendar: Calendar) -> Bool {
        calendar.component(.year, from: lhs) == calendar.component(.year, from: rhs)
            && calendar.component(.month, from: lhs) == calendar.component(.month, from: rhs)
    }

    private static func progress(spent: Decimal, limit: Decimal) -> Double {
        guard limit > .zero else {
            return 0
        }

        let ratio = min(max(spent / limit, .zero), Decimal(1))
        return NSDecimalNumber(decimal: ratio).doubleValue
    }

    private static func activeGoalContributions(
        _ goals: [Goal],
        on date: Date,
        calendar: Calendar
    ) -> Decimal {
        goals
            .filter { $0.status == .active }
            .reduce(.zero) { total, goal in
                total + GoalContribution.monthlyContribution(
                    targetAmount: goal.targetAmount,
                    savedAmount: goal.savedAmount,
                    targetDate: goal.targetDate,
                    manualMonthlyContribution: goal.manualMonthlyContribution,
                    calculationDate: date,
                    calendar: calendar
                )
            }
    }
}
