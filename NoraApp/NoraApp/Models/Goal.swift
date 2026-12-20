//
//  Goal.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

enum GoalPriority: String, Codable, CaseIterable {
    case low
    case medium
    case high
}

enum GoalStatus: String, Codable, CaseIterable {
    case active
    case paused
    case completed
    case archived
}

@Model
final class Goal {
    var id: UUID
    var name: String
    var targetAmount: Decimal
    var savedAmount: Decimal
    var targetDate: Date?
    var priority: GoalPriority
    var status: GoalStatus
    var manualMonthlyContribution: Decimal?
    var notificationsEnabled: Bool = false
    var calendarEnabled: Bool = false
    var calendarEventIdentifier: String?
    var createdAt: Date
    var updatedAt: Date

    var baseMonthlyContribution: Decimal? {
        GoalContribution.monthlyBaseContribution(
            targetAmount: targetAmount,
            targetDate: targetDate,
            manualMonthlyContribution: manualMonthlyContribution
        )
    }

    init(
        id: UUID = UUID(),
        name: String,
        targetAmount: Decimal,
        savedAmount: Decimal = .zero,
        targetDate: Date? = nil,
        priority: GoalPriority = .medium,
        status: GoalStatus = .active,
        manualMonthlyContribution: Decimal? = nil,
        notificationsEnabled: Bool = false,
        calendarEnabled: Bool = false,
        calendarEventIdentifier: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.targetAmount = targetAmount
        self.savedAmount = savedAmount
        self.targetDate = targetDate
        self.priority = priority
        self.status = status
        self.manualMonthlyContribution = manualMonthlyContribution
        self.notificationsEnabled = notificationsEnabled
        self.calendarEnabled = calendarEnabled
        self.calendarEventIdentifier = calendarEventIdentifier
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
