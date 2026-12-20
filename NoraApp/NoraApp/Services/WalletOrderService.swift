//
//  WalletOrderService.swift
//  NoraApp
//
//  Created by Codex on 18/05/26.
//

import Foundation
import SwiftData

@MainActor
enum WalletOrderService {
    static func sortedActiveWallets(_ wallets: [Wallet]) -> [Wallet] {
        wallets
            .filter { !$0.isArchived }
            .sorted(by: walletSort)
    }

    static func applyOrder(_ orderedWallets: [Wallet], modelContext: ModelContext) throws {
        let now = Date()
        var didChange = false

        for (index, wallet) in orderedWallets.enumerated() where wallet.sortOrder != index {
            wallet.sortOrder = index
            wallet.updatedAt = now
            didChange = true
        }

        if didChange {
            do { try modelContext.save() }
            catch {
                modelContext.rollback()
                throw error
            }
        }
    }

    static func nextSortOrder(in wallets: [Wallet]) -> Int {
        let usedOrders = Set(wallets.filter { !$0.isArchived }.map(\.sortOrder))
        return (usedOrders.max() ?? -1) + 1
    }

    static func defaultSortOrder(for kind: WalletKind, in wallets: [Wallet]) -> Int {
        guard kind != .custom else {
            return nextSortOrder(in: wallets)
        }

        let preferredOrder = defaultRank(for: kind)
        let usedOrders = Set(wallets.filter { !$0.isArchived }.map(\.sortOrder))

        if !usedOrders.contains(preferredOrder) {
            return preferredOrder
        }

        return (usedOrders.max() ?? -1) + 1
    }

    private static func walletSort(_ lhs: Wallet, _ rhs: Wallet) -> Bool {
        if lhs.sortOrder != rhs.sortOrder {
            return lhs.sortOrder < rhs.sortOrder
        }

        let lhsRank = defaultRank(for: lhs.kind)
        let rhsRank = defaultRank(for: rhs.kind)

        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }

        if lhs.createdAt != rhs.createdAt {
            return lhs.createdAt < rhs.createdAt
        }

        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func defaultRank(for kind: WalletKind) -> Int {
        switch kind {
        case .mainAccount:
            return 0
        case .cash:
            return 1
        case .custom:
            return 2
        }
    }
}
