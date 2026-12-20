//
//  DefaultCategorySeeder.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import SwiftData

enum DefaultCategorySeeder {
    static func seedIfNeeded(
        existingMacroCategories: [MacroCategory],
        modelContext: ModelContext
    ) {
        let existingDefaultNames = Set(
            existingMacroCategories
                .filter(\.isDefault)
                .map(\.name)
        )

        for categoryGroup in DefaultCategorySeed.makeCategoryModels()
        where !existingDefaultNames.contains(categoryGroup.macroCategory.name) {
            modelContext.insert(categoryGroup.macroCategory)
            categoryGroup.subCategories.forEach(modelContext.insert)
        }
    }
}
