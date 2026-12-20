//
//  AppSettings.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import Foundation
import SwiftData

@Model
final class AppSettings {
    var id: UUID
    var minimumThreshold: Decimal
    var currency: String
    var faceIDEnabled: Bool
    var widgetPrivacyEnabled: Bool
    var onboardingCompleted: Bool
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        minimumThreshold: Decimal = .zero,
        currency: String = NoraDefaults.currency,
        faceIDEnabled: Bool = false,
        widgetPrivacyEnabled: Bool = true,
        onboardingCompleted: Bool = false,
        createdAt: Date = .now,
        updatedAt: Date = .now
    ) {
        self.id = id
        self.minimumThreshold = minimumThreshold
        self.currency = currency
        self.faceIDEnabled = faceIDEnabled
        self.widgetPrivacyEnabled = widgetPrivacyEnabled
        self.onboardingCompleted = onboardingCompleted
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}
