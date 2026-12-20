//
//  GoalAllocationService.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Foundation
import SwiftData

struct GoalAllocationProposal: Identifiable {
    let goal: Goal
    let remainingAmount: Decimal
    let monthlyContribution: Decimal
    let proposedAmount: Decimal

    var id: UUID {
        goal.id
    }
}

struct GoalAllocationDraft: Identifiable {
    let goal: Goal
    let remainingAmount: Decimal
    let monthlyContribution: Decimal
    let proposedAmount: Decimal
    var amountText: String

    var id: UUID {
        goal.id
    }
}

enum GoalAllocationError: Error {
    case monthNotClosed
    case alreadyAllocated
    case noAvailableSavings
    case invalidAmounts
}

enum GoalAllocationService {
    static func availableSavings(from snapshot: MonthlySnapshot) -> Decimal {
        max(BudgetCalculator.roundedMoney(snapshot.savedAmount ?? .zero), .zero)
    }

    static func proposals(
        for snapshot: MonthlySnapshot,
        goals: [Goal],
        calendar: Calendar = .current
    ) -> [GoalAllocationProposal] {
        var remainingSavings = availableSavings(from: snapshot)
        let calculationDate = date(for: snapshot, calendar: calendar)

        return eligibleGoals(goals)
            .map { goal in
                let remainingAmount = remainingAmount(for: goal)
                let monthlyContribution = BudgetCalculator.roundedMoney(
                    GoalContribution.monthlyContribution(
                        targetAmount: goal.targetAmount,
                        savedAmount: goal.savedAmount,
                        targetDate: goal.targetDate,
                        manualMonthlyContribution: goal.manualMonthlyContribution,
                        calculationDate: calculationDate,
                        calendar: calendar
                    )
                )
                let candidate = min(max(monthlyContribution, .zero), remainingAmount, remainingSavings)
                let proposedAmount = BudgetCalculator.roundedMoney(candidate)
                remainingSavings = BudgetCalculator.roundedMoney(remainingSavings - proposedAmount)

                return GoalAllocationProposal(
                    goal: goal,
                    remainingAmount: remainingAmount,
                    monthlyContribution: monthlyContribution,
                    proposedAmount: proposedAmount
                )
            }
    }

    static func validationMessage(
        drafts: [GoalAllocationDraft],
        snapshot: MonthlySnapshot
    ) -> String? {
        let availableSavings = availableSavings(from: snapshot)
        var total = Decimal.zero

        for draft in drafts {
            guard let amount = DecimalInputParser.validatedAmount(from: draft.amountText, emptyIsZero: true) else {
                return "Usa importi validi con al massimo due decimali."
            }
            if amount < .zero {
                return "Gli importi non possono essere negativi."
            }

            if amount > draft.remainingAmount {
                return "Un importo supera il residuo dell'obiettivo."
            }

            total += amount
        }

        total = BudgetCalculator.roundedMoney(total)

        if total <= .zero {
            return "Inserisci almeno un importo da assegnare oppure salta questo passaggio."
        }

        if total > availableSavings {
            return "La somma assegnata supera il risparmio disponibile."
        }

        return nil
    }

    static func apply(
        drafts: [GoalAllocationDraft],
        to snapshot: MonthlySnapshot,
        in modelContext: ModelContext
    ) throws {
        guard snapshot.isClosed else {
            throw GoalAllocationError.monthNotClosed
        }

        guard !snapshot.goalsAllocated else {
            throw GoalAllocationError.alreadyAllocated
        }

        guard availableSavings(from: snapshot) > .zero else {
            throw GoalAllocationError.noAvailableSavings
        }

        guard validationMessage(drafts: drafts, snapshot: snapshot) == nil else {
            throw GoalAllocationError.invalidAmounts
        }

        let now = Date()

        for draft in drafts {
            let amount = BudgetCalculator.roundedMoney(DecimalInputParser.decimal(from: draft.amountText))

            guard amount > .zero else {
                continue
            }

            let updatedSavedAmount = min(
                BudgetCalculator.roundedMoney(draft.goal.savedAmount + amount),
                draft.goal.targetAmount
            )
            draft.goal.savedAmount = updatedSavedAmount
            draft.goal.updatedAt = now

            if updatedSavedAmount >= draft.goal.targetAmount {
                draft.goal.status = .completed
            }
        }

        snapshot.goalsAllocated = true
        snapshot.goalsAllocatedAt = now
        snapshot.updatedAt = now

        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    static func progress(savedAmount: Decimal, targetAmount: Decimal) -> Decimal {
        guard targetAmount > .zero else {
            return .zero
        }

        let ratio = min(max(savedAmount / targetAmount, .zero), Decimal(1))
        return BudgetCalculator.roundedMoney(ratio * Decimal(100))
    }

    static func remainingAmount(for goal: Goal) -> Decimal {
        BudgetCalculator.roundedMoney(max(goal.targetAmount - goal.savedAmount, .zero))
    }

    private static func eligibleGoals(_ goals: [Goal]) -> [Goal] {
        goals
            .filter { $0.status == .active && remainingAmount(for: $0) > .zero }
            .sorted { lhs, rhs in
                let lhsRank = priorityRank(lhs.priority)
                let rhsRank = priorityRank(rhs.priority)

                if lhsRank != rhsRank {
                    return lhsRank < rhsRank
                }

                switch (lhs.targetDate, rhs.targetDate) {
                case let (lhsDate?, rhsDate?) where lhsDate != rhsDate:
                    return lhsDate < rhsDate
                case (_?, nil):
                    return true
                case (nil, _?):
                    return false
                default:
                    return lhs.createdAt < rhs.createdAt
                }
            }
    }

    private static func priorityRank(_ priority: GoalPriority) -> Int {
        switch priority {
        case .high:
            return 0
        case .medium:
            return 1
        case .low:
            return 2
        }
    }

    private static func date(for snapshot: MonthlySnapshot, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: snapshot.year, month: snapshot.month, day: 1)) ?? .now
    }
}
