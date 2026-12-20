//
//  TransactionBalanceService.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Foundation

enum TransactionBalanceService {
    static func apply(type: TransactionType, amount: Decimal, to wallet: Wallet, at date: Date) {
        switch type {
        case .expense:
            wallet.balance -= amount
        case .income:
            wallet.balance += amount
        }

        wallet.updatedAt = date
    }

    static func rollback(type: TransactionType, amount: Decimal, from wallet: Wallet?, at date: Date) {
        guard let wallet else {
            return
        }

        switch type {
        case .expense:
            wallet.balance += amount
        case .income:
            wallet.balance -= amount
        }

        wallet.updatedAt = date
    }
}
