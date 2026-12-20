import SwiftUI

struct PocketlyWidgetBackground: View {
    let palette: PocketlyPalette
    var body: some View {
        ZStack {
            Color(red: 0.024, green: 0.020, blue: 0.030)
            RadialGradient(colors: [palette.selected.opacity(0.39), palette.selected.opacity(0.08), .clear],
                           center: .topLeading, startRadius: 0, endRadius: 240)
        }
    }
}

/// The same content is used by WidgetKit and the app's visual previews.
struct PocketlyWidgetPanel: View {
    enum Size { case small, medium, large }
    let snapshot: NoraWidgetSnapshot
    let date: Date
    let size: Size
    var fullColor = true
    private var palette: PocketlyPalette { PocketlyPalette(snapshot.themeRGB) }
    private var accent: Color { fullColor ? palette.accent : .primary }
    private var ink: Color { fullColor ? .white : .primary }

    private var dailyTitle: String {
        snapshot.isCurrent(at: date) ? "Spendibile oggi" : "Budget del \(snapshot.updated.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "it_IT"))))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: size == .large ? 12 : 6) {
            HStack(spacing: 5) {
                Image(systemName: "wallet.bifold.fill").foregroundStyle(accent).accessibilityHidden(true)
                Text("Pocketly").fontWeight(.bold)
                Spacer(minLength: 0)
                if size != .small, let info = snapshot.summary, snapshot.isCurrent(at: date) {
                    Text(info.days == 1 ? "Ultimo giorno" : "\(info.days) giorni residui")
                        .font(.caption2.weight(.medium)).foregroundStyle(ink.opacity(0.8))
                }
            }.font(.subheadline)
            if let info = snapshot.summary, snapshot.configured {
                details(info)
            } else {
                Spacer(minLength: 0)
                let locked = snapshot.configured && snapshot.summary == nil
                Image(systemName: locked ? "lock.fill" : "arrow.clockwise").foregroundStyle(accent).font(.title3)
                Text(locked ? "Dati nascosti" : "Apri Pocketly").font(.headline)
                Text(locked ? "Apri l’app per i dettagli" : "Aggiorna il budget di oggi")
                    .font(.caption).foregroundStyle(ink.opacity(0.78)).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(ink).fontDesign(.rounded).monospacedDigit()
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
    }

    @ViewBuilder private func details(_ info: NoraWidgetSnapshot.Summary) -> some View {
        switch size {
        case .small:
            Spacer(minLength: 0)
            metric(dailyTitle, info.daily, prominent: true)
            Spacer(minLength: 0)
            progress(info)
            Text(snapshot.isCurrent(at: date) ? (info.days == 1 ? "Ultimo giorno" : "\(info.days) giorni residui") : "Ultimo riepilogo").font(.caption2)
        case .medium:
            Spacer(minLength: 0)
            HStack(alignment: .top, spacing: 12) {
                metric(dailyTitle, info.daily, prominent: true)
                metric("Residuo mese", info.remaining, prominent: false)
            }
            Spacer(minLength: 0)
            progress(info)
            spendingLine(info)
        case .large:
            Spacer(minLength: 0)
            metric(dailyTitle, info.daily, prominent: true)
            VStack(alignment: .leading, spacing: 9) {
                metric("Budget residuo del mese", info.remaining, prominent: false)
                progress(info)
                spendingLine(info)
            }
            .padding(14).background { if fullColor { RoundedRectangle(cornerRadius: 18).fill(palette.highlight) } }
            Spacer(minLength: 0)
            if let balance = info.firstBalance {
                HStack {
                    Image(systemName: "creditcard").foregroundStyle(accent)
                    Text("Primo conto").font(.subheadline)
                    Spacer(minLength: 4)
                    Text(balance).font(.headline).lineLimit(1).minimumScaleFactor(0.6)
                }.padding(12).background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
            }
            Text("Aggiornato alle \(snapshot.updated.formatted(.dateTime.hour().minute().locale(Locale(identifier: "it_IT"))))")
                .font(.caption2).foregroundStyle(ink.opacity(0.75))
        }
    }

    private func metric(_ title: String, _ amount: String, prominent: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(ink.opacity(0.82))
            Text(amount).font(prominent ? .title.bold() : .title3.bold())
        }.lineLimit(1).minimumScaleFactor(0.54).frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
    }

    private func spendingLine(_ info: NoraWidgetSnapshot.Summary) -> some View {
        HStack(spacing: 4) {
            Text("Spesi \(info.spent)")
            Spacer(minLength: 0)
            Text("Limite \(info.limit)")
        }.font(.caption2).lineLimit(1).minimumScaleFactor(0.7)
    }

    private func progress(_ info: NoraWidgetSnapshot.Summary) -> some View {
        ProgressView(value: min(1, max(0, info.progress)))
            .tint(accent).accessibilityLabel("Limite mensile utilizzato")
    }
}
