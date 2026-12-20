//
//  MonthlySnapshot.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Foundation
import SwiftData

@Model
final class MonthlySnapshot {
    var id: UUID
    var year: Int
    var month: Int
    @Attribute(.unique) var periodKey: String
    var openingTotalBalance: Decimal
    var closingTotalBalance: Decimal?
    var savedAmount: Decimal?
    var incomeTotal: Decimal?
    var expenseTotal: Decimal?
    var createdAt: Date
    var updatedAt: Date
    var isClosed: Bool
    var goalsAllocated: Bool = false
    var goalsAllocatedAt: Date?

    init(
        id: UUID = UUID(),
        year: Int,
        month: Int,
        openingTotalBalance: Decimal,
        closingTotalBalance: Decimal? = nil,
        savedAmount: Decimal? = nil,
        incomeTotal: Decimal? = nil,
        expenseTotal: Decimal? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now,
        isClosed: Bool = false,
        goalsAllocated: Bool = false,
        goalsAllocatedAt: Date? = nil
    ) {
        self.id = id
        self.year = year
        self.month = month
        self.periodKey = MonthlySnapshot.periodKey(year: year, month: month)
        self.openingTotalBalance = openingTotalBalance
        self.closingTotalBalance = closingTotalBalance
        self.savedAmount = savedAmount
        self.incomeTotal = incomeTotal
        self.expenseTotal = expenseTotal
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isClosed = isClosed
        self.goalsAllocated = goalsAllocated
        self.goalsAllocatedAt = goalsAllocatedAt
    }

    static func periodKey(year: Int, month: Int) -> String {
        "\(year)-\(String(format: "%02d", month))"
    }
}
