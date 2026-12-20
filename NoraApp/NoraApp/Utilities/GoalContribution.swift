//
//  GoalContribution.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation

enum GoalContribution {
    static func monthlyBaseContribution(
        targetAmount: Decimal,
        targetDate: Date?,
        manualMonthlyContribution: Decimal?
    ) -> Decimal? {
        if let manualMonthlyContribution {
            return manualMonthlyContribution
        }

        guard targetDate == nil else {
            return nil
        }

        return targetAmount * Decimal(10) / Decimal(100)
    }

    static func monthlyContribution(
        targetAmount: Decimal,
        savedAmount: Decimal,
        targetDate: Date?,
        manualMonthlyContribution: Decimal?,
        calculationDate: Date,
        calendar: Calendar = .current
    ) -> Decimal {
        let remainingAmount = targetAmount - savedAmount

        guard remainingAmount > .zero else {
            return .zero
        }

        if let manualMonthlyContribution {
            return manualMonthlyContribution
        }

        guard let targetDate else {
            return targetAmount * Decimal(10) / Decimal(100)
        }

        let months = monthsRemaining(
            from: calculationDate,
            through: targetDate,
            calendar: calendar
        )

        return remainingAmount / Decimal(months)
    }

    private static func monthsRemaining(
        from startDate: Date,
        through endDate: Date,
        calendar: Calendar
    ) -> Int {
        let start = calendar.dateComponents([.year, .month], from: startDate)
        let end = calendar.dateComponents([.year, .month], from: endDate)

        guard
            let startYear = start.year,
            let startMonth = start.month,
            let endYear = end.year,
            let endMonth = end.month
        else {
            return 1
        }

        let monthDistance = ((endYear - startYear) * 12) + (endMonth - startMonth) + 1
        return max(monthDistance, 1)
    }
}
