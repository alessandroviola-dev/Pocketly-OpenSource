//
//  FutureExpense.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

enum FutureExpenseStatus: String, Codable, CaseIterable {
    case planned
    case paid
    case cancelled
}

@Model
final class FutureExpense {
    var id: UUID
    var name: String
    var amount: Decimal
    var expectedDate: Date
    var wallet: Wallet?
    var macroCategory: MacroCategory?
    var subCategory: SubCategory?
    var status: FutureExpenseStatus
    var notificationsEnabled: Bool = false
    var calendarEnabled: Bool = false
    var calendarEventIdentifier: String?
    var note: String?
    var paidTransaction: Transaction?
    var createdAt: Date
    var updatedAt: Date

    // Budget rule for Milestone 3: planned expenses reduce the available budget;
    // paid expenses must not be counted again when linked to their transaction.
    init(
        id: UUID = UUID(),
        name: String,
        amount: Decimal,
        expectedDate: Date,
        wallet: Wallet? = nil,
        macroCategory: MacroCategory? = nil,
        subCategory: SubCategory? = nil,
        status: FutureExpenseStatus = .planned,
        notificationsEnabled: Bool = false,
        calendarEnabled: Bool = false,
        calendarEventIdentifier: String? = nil,
        note: String? = nil,
        paidTransaction: Transaction? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.amount = amount
        self.expectedDate = expectedDate
        self.wallet = wallet
        self.macroCategory = macroCategory
        self.subCategory = subCategory
        self.status = status
        self.notificationsEnabled = notificationsEnabled
        self.calendarEnabled = calendarEnabled
        self.calendarEventIdentifier = calendarEventIdentifier
        self.note = note
        self.paidTransaction = paidTransaction
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
