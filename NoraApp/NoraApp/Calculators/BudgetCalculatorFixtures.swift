//
//  BudgetCalculatorFixtures.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation

enum BudgetCalculatorFixtures {
    static func officialCase() -> BudgetCalculationResult {
        BudgetCalculator.calculate(
            input(
                calculationDate: date(year: 2026, month: 6, day: 1),
                mainAccountBalance: Decimal(5000)
            )
        )
    }

    static func afterSmallExpenseCase() -> BudgetCalculationResult {
        BudgetCalculator.calculate(
            input(
                calculationDate: date(year: 2026, month: 6, day: 2),
                mainAccountBalance: Decimal(4980)
            )
        )
    }

    static func afterLargeExpenseCase() -> BudgetCalculationResult {
        BudgetCalculator.calculate(
            input(
                calculationDate: date(year: 2026, month: 6, day: 2),
                mainAccountBalance: Decimal(4800)
            )
        )
    }

    private static func input(calculationDate: Date, mainAccountBalance: Decimal) -> BudgetCalculationInput {
        BudgetCalculationInput(
            calculationDate: calculationDate,
            wallets: [
                Wallet(name: "Conto principale", kind: .mainAccount, balance: mainAccountBalance),
                Wallet(name: "Contanti", kind: .cash, balance: .zero)
            ],
            fixedExpenses: [
                FixedExpense(name: "Rata macchina", amount: Decimal(376)),
                FixedExpense(name: "OpenAI", amount: Decimal(20)),
                FixedExpense(name: "Starlink", amount: Decimal(30))
            ],
            futureExpenses: [
                FutureExpense(
                    name: "Viaggio luglio",
                    amount: Decimal(1200),
                    expectedDate: date(year: 2026, month: 7, day: 1),
                    status: .planned
                )
            ],
            goals: [
                Goal(
                    name: "PC",
                    targetAmount: Decimal(2300),
                    savedAmount: .zero,
                    status: .active
                )
            ],
            minimumThreshold: .zero,
            calendar: calendar
        )
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return calendar
    }()

    private static func date(year: Int, month: Int, day: Int) -> Date {
        DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: year,
            month: month,
            day: day
        ).date ?? Date(timeIntervalSince1970: 0)
    }
}
