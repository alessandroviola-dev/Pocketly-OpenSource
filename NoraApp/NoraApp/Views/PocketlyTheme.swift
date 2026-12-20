import SwiftUI
import Observation

@MainActor @Observable
final class PocketlyTheme {
    static let shared = PocketlyTheme()
    private static let key = "pocketly.theme.srgb"
    private(set) var palette: PocketlyPalette

    private init() {
        let saved = UserDefaults.standard.object(forKey: Self.key) as? Int
        palette = PocketlyPalette(saved ?? PocketlyPalette.original)
    }

    func save(_ rgb: Int) {
        palette = PocketlyPalette(rgb)
        UserDefaults.standard.set(palette.rgb, forKey: Self.key)
    }
}

struct ThemeSelection: View {
    @Binding var rgb: Int
    @Environment(\.self) private var environment
    private var palette: PocketlyPalette { PocketlyPalette(rgb) }
    private let choices = [0xD61740, 0xD45D10, 0x008564, 0x1477E1, 0x8347EB, 0xB92990]
    private let names = ["Rubino", "Arancio", "Smeraldo", "Blu", "Viola", "Fucsia"]

    private var selection: Binding<Color> {
        Binding(get: { palette.selected }, set: { value in
            let resolved = value.resolve(in: environment)
            func byte(_ component: Float) -> Int { Int((min(1, max(0, component)) * 255).rounded()) }
            rgb = (byte(resolved.red) << 16) | (byte(resolved.green) << 8) | byte(resolved.blue)
        })
    }

    var body: some View {
        Section {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) {
                    PocketlyRowIcon(systemName: "wallet.bifold.fill", tint: palette.accent)
                    Text("Pocketly").font(.headline).fixedSize()
                    Spacer()
                    Text(String(format: "#%06X", rgb)).font(.caption.monospaced()).fixedSize()
                }
                VStack(alignment: .leading) {
                    Text("Pocketly").font(.headline)
                    Text(String(format: "#%06X", rgb)).font(.caption.monospaced())
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.padding(14).foregroundStyle(.white).background(palette.highlight, in: RoundedRectangle(cornerRadius: 16))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 4)], spacing: 4) {
                ForEach(choices.indices, id: \.self) { i in
                    Button { rgb = choices[i] } label: {
                        Circle().fill(PocketlyPalette(choices[i]).selected).frame(width: 32, height: 32)
                            .overlay { if rgb == choices[i] { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(names[i])
                        .accessibilityAddTraits(rgb == choices[i] ? .isSelected : [])
                }
            }
            ColorPicker("Colore personalizzato", selection: selection, supportsOpacity: false)
            Button("Ripristina rosso originale") { rgb = PocketlyPalette.original }
                .disabled(rgb == PocketlyPalette.original)
        } header: {
            Text("Colore di sfondo")
        } footer: {
            Text("Salva per applicare il colore a sfondi, pulsanti e widget. Le tonalità vengono adattate per mantenere leggibili gli importi.")
        }
    }
}
