import SwiftUI

// One palette for every app surface, including pushed views and modal editors.
enum PocketlyUI {
    static let canvas = Color(red: 0.016, green: 0.014, blue: 0.021)
    static let primaryText = Color.white
    static let secondaryText = rgb(0xB9B2B7)
    static var palette: PocketlyPalette { PocketlyTheme.shared.palette }
    static var accent: Color { palette.accent }
    static var controlTint: Color { palette.control }
    static let incomeGreen = rgb(0x55E0AE)
    static let expenseRed = rgb(0xFF8898)
    static let innerFill = Color.white.opacity(0.065)
    static let stroke = Color.white.opacity(0.085)
    static let surface = LinearGradient(colors: [rgb(0x211F22), rgb(0x141316)], startPoint: .top, endPoint: .bottom)
    static var highlight: LinearGradient { palette.highlight }
    static var account: LinearGradient { palette.account }
    static var actionTray: LinearGradient { palette.actionTray }
    static var graph: LinearGradient { LinearGradient(colors: [accent, controlTint], startPoint: .top, endPoint: .bottom) }

    private static func rgb(_ value: Int) -> Color {
        Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
              blue: Double(value & 255) / 255)
    }
}

struct PocketlyBackdrop: View {
    var body: some View {
        PocketlyUI.canvas.overlay(alignment: .top) {
            RadialGradient(colors: [PocketlyUI.palette.selected.opacity(0.35), PocketlyUI.palette.selected.opacity(0.12), .clear],
                           center: UnitPoint(x: 0.23, y: -0.10), startRadius: 0, endRadius: 330)
                .frame(height: 320)
        }.ignoresSafeArea().allowsHitTesting(false)
    }
}

struct PocketlyRowIcon: View {
    let systemName: String
    let tint: Color

    var body: some View {
        Image(systemName: systemName)
            .font(.body.weight(.medium))
            .foregroundStyle(tint)
            .frame(width: 40, height: 40)
            .background(PocketlyUI.innerFill, in: RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}

struct PocketlyPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline).foregroundStyle(.white)
            .padding(.horizontal, 12).frame(maxWidth: .infinity, minHeight: 50)
            .glassEffect(.regular.tint(PocketlyUI.controlTint).interactive(), in: .capsule)
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
    }
}

struct PocketlyMoneyField: View {
    let title: String
    @Binding var text: String
    var autofocus = false
    @FocusState private var focused: Bool
    @State private var didFocus = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(PocketlyUI.secondaryText)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                TextField("0,00", text: $text).keyboardType(.decimalPad)
                    .focused($focused)
                    .onAppear {
                        guard autofocus, !didFocus else { return }
                        didFocus = true
                        focused = true
                    }
                    .font(.title2.weight(.semibold)).monospacedDigit().accessibilityLabel(title)
                Text("EUR").font(.caption.weight(.bold)).foregroundStyle(PocketlyUI.secondaryText)
            }
        }.padding(.vertical, 5)
    }
}

struct PocketlySummary: View {
    let symbol: String
    let title: String
    let amount: Decimal
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.subheadline.weight(.medium))
                Text(MoneyFormatter.string(amount)).font(.title.bold()).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.65)
                Text(detail).font(.footnote).foregroundStyle(PocketlyUI.secondaryText)
            }
            Spacer(minLength: 0)
            PocketlyRowIcon(systemName: symbol, tint: PocketlyUI.accent)
        }.padding(18).pocketlyGlassCard(highlighted: true)
            .accessibilityElement(children: .combine).pocketlyPlainListRow()
    }
}

struct PocketlyIntro: View {
    let symbol: String
    let title: String
    let detail: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol).font(.title.weight(.medium)).foregroundStyle(PocketlyUI.accent)
                .frame(width: 64, height: 64).glassEffect(.regular, in: .circle).accessibilityHidden(true)
            Text(title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            Text(detail).font(.subheadline).foregroundStyle(PocketlyUI.secondaryText)
        }
        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.vertical, 12)
    }
}

extension View {
    func pocketlyTheme() -> some View {
        preferredColorScheme(.dark).tint(PocketlyUI.accent).fontDesign(.rounded)
            .environment(\.locale, Locale(identifier: "it_IT"))
    }

    func pocketlyScreenBackground() -> some View {
        background { PocketlyBackdrop() }
            .toolbarBackground(.hidden, for: .navigationBar)
            .tint(PocketlyUI.accent)
    }

    func pocketlyGlassCard(cornerRadius: CGFloat = 22, highlighted: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return background(highlighted ? PocketlyUI.highlight : PocketlyUI.surface, in: shape)
            .overlay { shape.strokeBorder(PocketlyUI.stroke, lineWidth: 0.75).allowsHitTesting(false) }
    }

    func pocketlyListStyle() -> some View {
        listStyle(.plain).scrollContentBackground(.hidden).pocketlyScreenBackground()
            .listSectionSpacing(14).navigationBarTitleDisplayMode(.inline)
    }

    func pocketlyFormStyle() -> some View {
        scrollContentBackground(.hidden).pocketlyScreenBackground()
            .listSectionSpacing(16).navigationBarTitleDisplayMode(.inline)
            .environment(\.defaultMinListRowHeight, 50)
            .scrollDismissesKeyboard(.interactively)
            .presentationBackground { PocketlyBackdrop() }
    }

    func pocketlyListRowCard(cornerRadius: CGFloat = 18) -> some View {
        frame(maxWidth: .infinity, alignment: .leading).padding(14)
            .pocketlyGlassCard(cornerRadius: cornerRadius).pocketlyPlainListRow()
    }

    func pocketlyPlainListRow() -> some View {
        listRowInsets(EdgeInsets(top: 5, leading: 16, bottom: 5, trailing: 16))
            .listRowSeparator(.hidden).listRowBackground(Color.clear)
    }
}
