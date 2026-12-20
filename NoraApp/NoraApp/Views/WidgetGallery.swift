#if DEBUG
import SwiftUI

/// Offline design review using WidgetKit's content view with fictional numbers.
struct WidgetGallery: View {
    private var sample: NoraWidgetSnapshot {
        let rgb = ProcessInfo.processInfo.environment["POCKETLY_RGB"].flatMap { Int($0, radix: 16) }
        return NoraWidgetSnapshot.make(updated: .now, themeRGB: rgb ?? PocketlyPalette.original, privacy: false) {
            NoraWidgetSnapshot.example.summary!
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 16) {
                    panel(.small, width: 158, height: 158)
                    panel(.small, width: 158, height: 158, hidden: true)
                }
                panel(.medium, width: 332, height: 158)
                panel(.large, width: 332, height: 346)
            }.padding(.vertical, 12).frame(maxWidth: .infinity)
        }.background(Color(white: 0.19)).preferredColorScheme(.dark)
    }

    private func panel(_ size: PocketlyWidgetPanel.Size, width: CGFloat, height: CGFloat, hidden: Bool = false) -> some View {
        let data = sample
        let privateData = data.visible(at: .now, consent: false)
        return PocketlyWidgetPanel(snapshot: hidden ? privateData : data, date: .now, size: size)
            .padding(16).frame(width: width, height: height)
            .background(PocketlyWidgetBackground(palette: PocketlyPalette(data.themeRGB)))
            .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

#Preview("Widget · dimensioni e privacy") { WidgetGallery() }
#endif
