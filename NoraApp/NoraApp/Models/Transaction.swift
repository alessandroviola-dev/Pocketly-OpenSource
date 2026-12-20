//
//  Transaction.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

enum TransactionType: String, Codable, CaseIterable {
    case income
    case expense
}

@Model
final class Transaction {
    var id: UUID
    var type: TransactionType
    var amount: Decimal
    var date: Date
    var wallet: Wallet?
    var macroCategory: MacroCategory?
    var subCategory: SubCategory?
    var note: String?
    var linkedFutureExpense: FutureExpense?
    var linkedFixedExpense: FixedExpense?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        type: TransactionType,
        amount: Decimal,
        date: Date = .now,
        wallet: Wallet? = nil,
        macroCategory: MacroCategory? = nil,
        subCategory: SubCategory? = nil,
        note: String? = nil,
        linkedFutureExpense: FutureExpense? = nil,
        linkedFixedExpense: FixedExpense? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.type = type
        self.amount = amount
        self.date = date
        self.wallet = wallet
        self.macroCategory = macroCategory
        self.subCategory = subCategory
        self.note = note
        self.linkedFutureExpense = linkedFutureExpense
        self.linkedFixedExpense = linkedFixedExpense
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
