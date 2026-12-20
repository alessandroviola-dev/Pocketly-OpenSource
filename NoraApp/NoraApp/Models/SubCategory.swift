//
//  SubCategory.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

@Model
final class SubCategory {
    var id: UUID
    var name: String
    var macroCategory: MacroCategory
    var sortOrder: Int
    var isDefault: Bool
    var isArchived: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        macroCategory: MacroCategory,
        sortOrder: Int,
        isDefault: Bool = false,
        isArchived: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.macroCategory = macroCategory
        self.sortOrder = sortOrder
        self.isDefault = isDefault
        self.isArchived = isArchived
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
