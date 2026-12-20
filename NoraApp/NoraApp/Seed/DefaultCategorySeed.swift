//
//  DefaultCategorySeed.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation

struct DefaultMacroCategorySeed: Identifiable, Equatable {
    let id: UUID
    let name: String
    let sortOrder: Int
    let subCategories: [DefaultSubCategorySeed]

    init(
        id: UUID = UUID(),
        name: String,
        sortOrder: Int,
        subCategories: [DefaultSubCategorySeed]
    ) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.subCategories = subCategories
    }
}

struct DefaultSubCategorySeed: Identifiable, Equatable {
    let id: UUID
    let name: String
    let sortOrder: Int

    init(id: UUID = UUID(), name: String, sortOrder: Int) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
    }
}

enum DefaultCategorySeed {
    static let macroCategories: [DefaultMacroCategorySeed] = [
        macro("Casa", 0, [
            "Affitto",
            "Mutuo",
            "Bollette",
            "Arredamento",
            "Manutenzione casa"
        ]),
        macro("Auto", 1, [
            "Benzina",
            "Assicurazione",
            "Bollo",
            "Manutenzione",
            "Parcheggi",
            "Lavaggio"
        ]),
        macro("Cibo", 2, [
            "Spesa",
            "Ristorante",
            "Bar",
            "Pranzo fuori"
        ]),
        macro("Salute", 3, [
            "Farmacia",
            "Visite",
            "Esami",
            "Palestra/benessere"
        ]),
        macro("Lavoro", 4, [
            "Strumenti",
            "Software",
            "Trasferte",
            "Formazione"
        ]),
        macro("Svago", 5, [
            "Uscite",
            "Cinema/eventi",
            "Hobby",
            "Regali"
        ]),
        macro("Abbonamenti", 6, [
            "Telefono",
            "Streaming",
            "Software",
            "Internet",
            "AI tools"
        ]),
        macro("Risparmio", 7, [
            "Fondo emergenza",
            "Obiettivi",
            "Investimenti"
        ]),
        macro("Extra", 8, [
            "Imprevisti",
            "Altro"
        ])
    ]

    static func makeCategoryModels() -> [(macroCategory: MacroCategory, subCategories: [SubCategory])] {
        macroCategories.map { macroSeed in
            let macroCategory = MacroCategory(
                name: macroSeed.name,
                sortOrder: macroSeed.sortOrder,
                isDefault: true
            )

            let subCategories = macroSeed.subCategories.map { subSeed in
                SubCategory(
                    name: subSeed.name,
                    macroCategory: macroCategory,
                    sortOrder: subSeed.sortOrder,
                    isDefault: true
                )
            }

            return (macroCategory, subCategories)
        }
    }

    private static func macro(
        _ name: String,
        _ sortOrder: Int,
        _ subCategoryNames: [String]
    ) -> DefaultMacroCategorySeed {
        DefaultMacroCategorySeed(
            name: name,
            sortOrder: sortOrder,
            subCategories: subCategoryNames.enumerated().map { index, name in
                DefaultSubCategorySeed(name: name, sortOrder: index)
            }
        )
    }
}
