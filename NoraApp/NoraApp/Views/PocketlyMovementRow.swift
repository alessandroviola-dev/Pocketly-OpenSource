import SwiftUI

struct PocketlyMovementRow: View {
    let transaction: Transaction
    var hidden = false
    @Environment(\.dynamicTypeSize) private var typeSize

    private var income: Bool { transaction.type == .income }
    private var title: String {
        [transaction.note, transaction.subCategory?.name, transaction.macroCategory?.name]
            .compactMap { $0 }.first { !$0.isEmpty } ?? (income ? "Entrata" : "Uscita")
    }
    private var subtitle: String {
        let day = transaction.date.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "it_IT")))
        let category = transaction.subCategory?.name ?? transaction.macroCategory?.name
        return [day, transaction.wallet?.displayName, category == title ? nil : category]
            .compactMap { $0 }.joined(separator: " · ")
    }
    private var amount: some View {
        Text(hidden ? "•••••" : (income ? "+" : "−") + MoneyFormatter.string(transaction.amount))
            .foregroundStyle(income ? PocketlyUI.incomeGreen : PocketlyUI.primaryText)
            .monospacedDigit().font(.subheadline.weight(.semibold))
    }

    var body: some View {
        HStack(spacing: 12) {
            PocketlyRowIcon(systemName: income ? "arrow.down.left" : "arrow.up.right",
                            tint: income ? PocketlyUI.incomeGreen : PocketlyUI.accent)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.white).lineLimit(2)
                Text(subtitle).font(.caption).foregroundStyle(PocketlyUI.secondaryText)
                if typeSize.isAccessibilitySize { amount }
            }
            Spacer(minLength: 0)
            if !typeSize.isAccessibilitySize { amount.lineLimit(1).minimumScaleFactor(0.75).layoutPriority(1) }
        }
        .padding(.vertical, 9).frame(minHeight: 52).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
