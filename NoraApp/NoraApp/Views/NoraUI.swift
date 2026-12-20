//
//  NoraUI.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftUI

enum NoraUI {
    static let screenBackground = Color(.secondarySystemGroupedBackground)
    static let surface = Color(.systemBackground)
    static let subtleSurface = Color(.tertiarySystemGroupedBackground)
    static let primary = Color.black
}

struct NoraRowIcon: View {
    let systemName: String
    let tint: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(tint)
            .frame(width: 34, height: 34)
            .background(tint.opacity(0.12))
            .clipShape(Circle())
    }
}

struct NoraPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(NoraUI.primary.opacity(configuration.isPressed ? 0.82 : 1))
            .clipShape(Capsule())
    }
}

extension View {
    func noraScreenBackground() -> some View {
        background(NoraUI.screenBackground.ignoresSafeArea())
    }

    func noraListStyle() -> some View {
        listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(NoraUI.screenBackground)
    }

    func noraFormStyle() -> some View {
        scrollContentBackground(.hidden)
            .background(NoraUI.screenBackground)
    }

    func noraCard(cornerRadius: CGFloat = 24) -> some View {
        background(NoraUI.surface)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.055), radius: 16, y: 9)
    }
}
