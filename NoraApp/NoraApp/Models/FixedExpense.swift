//
//  FixedExpense.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

enum FixedExpenseFrequency: String, Codable, CaseIterable {
    case monthly
}

enum FixedExpenseStatus: String, Codable, CaseIterable {
    case active
    case paused
    case archived
}

@Model
final class FixedExpense {
    var id: UUID
    var name: String
    var amount: Decimal
    var frequency: FixedExpenseFrequency
    var expectedDayOfMonth: Int?
    var wallet: Wallet?
    var macroCategory: MacroCategory?
    var subCategory: SubCategory?
    var notificationsEnabled: Bool
    var calendarEnabled: Bool = false
    var calendarEventIdentifier: String?
    var status: FixedExpenseStatus
    var lastPaidDate: Date?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        amount: Decimal,
        frequency: FixedExpenseFrequency = .monthly,
        expectedDayOfMonth: Int? = nil,
        wallet: Wallet? = nil,
        macroCategory: MacroCategory? = nil,
        subCategory: SubCategory? = nil,
        notificationsEnabled: Bool = false,
        calendarEnabled: Bool = false,
        calendarEventIdentifier: String? = nil,
        status: FixedExpenseStatus = .active,
        lastPaidDate: Date? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.frequency = frequency
        self.expectedDayOfMonth = expectedDayOfMonth
        self.wallet = wallet
        self.macroCategory = macroCategory
        self.subCategory = subCategory
        self.notificationsEnabled = notificationsEnabled
        self.calendarEnabled = calendarEnabled
        self.calendarEventIdentifier = calendarEventIdentifier
        self.status = status
        self.lastPaidDate = lastPaidDate
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension FixedExpense {
    func isPaid(inMonthOf date: Date = .now, calendar: Calendar = .current) -> Bool {
        guard let lastPaidDate else {
            return false
        }

        return calendar.component(.year, from: lastPaidDate) == calendar.component(.year, from: date)
            && calendar.component(.month, from: lastPaidDate) == calendar.component(.month, from: date)
    }
}
