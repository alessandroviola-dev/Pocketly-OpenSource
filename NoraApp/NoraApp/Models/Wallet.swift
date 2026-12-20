//
//  Wallet.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

enum WalletKind: String, Codable, CaseIterable {
    case mainAccount
    case cash
    case custom
}

@Model
final class Wallet {
    var id: UUID
    var name: String
    var kind: WalletKind
    var balance: Decimal
    var currency: String
    var sortOrder: Int = 0
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        kind: WalletKind,
        balance: Decimal = .zero,
        currency: String = NoraDefaults.currency,
        sortOrder: Int = 0,
        isArchived: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.balance = balance
        self.currency = currency
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

extension Wallet {
    var displayName: String {
        switch kind {
        case .mainAccount:
            return name
        case .cash:
            return "Contanti"
        case .custom:
            return name
        }
    }

    var kindTitle: String {
        switch kind {
        case .mainAccount:
            return "Conto principale"
        case .cash:
            return "Contanti"
        case .custom:
            return "Conto"
        }
    }
}
