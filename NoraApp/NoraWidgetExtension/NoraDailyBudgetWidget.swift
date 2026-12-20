import SwiftUI
import WidgetKit

struct NoraDailyBudgetEntry: TimelineEntry {
    let date: Date
    let snapshot: NoraWidgetSnapshot
}

struct NoraDailyBudgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> NoraDailyBudgetEntry {
        NoraDailyBudgetEntry(date: .now, snapshot: .example)
    }

    func getSnapshot(in context: Context, completion: @escaping (NoraDailyBudgetEntry) -> Void) {
        let now = Date.now
        completion(NoraDailyBudgetEntry(date: now, snapshot: context.isPreview ? .example :
            (NoraWidgetSnapshotStore.load(at: now, calendar: .current) ?? .empty)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NoraDailyBudgetEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = NoraWidgetSnapshotStore.load(at: now, calendar: calendar) ?? .empty
        let midnight = snapshot.expiry(at: now, calendar: calendar)
        var entries = [NoraDailyBudgetEntry(date: now, snapshot: snapshot)]
        // A redacted entry is available at midnight even if iOS defers the next provider call.
        if let midnight {
            entries.append(NoraDailyBudgetEntry(date: midnight, snapshot: snapshot.visible(at: midnight, consent: false)))
        }
        let retry = now.addingTimeInterval(3600)
        // With consent, a missing read can be transient (complete file protection while locked).
        // Without consent, wait for the app's explicit reload instead of periodic wakeups.
        let policy: TimelineReloadPolicy = NoraWidgetSnapshotStore.consent ? .after(min(midnight ?? retry, retry)) : .never
        completion(Timeline(entries: entries, policy: policy))
    }
}

struct NoraDailyBudgetWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var mode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    let entry: NoraDailyBudgetEntry

    var body: some View {
        PocketlyWidgetPanel(snapshot: entry.snapshot, date: entry.date,
                            size: family == .systemLarge ? .large : family == .systemMedium ? .medium : .small,
                            fullColor: mode == .fullColor && showsBackground)
            .privacySensitive()
            .containerBackground(for: .widget) {
                PocketlyWidgetBackground(palette: PocketlyPalette(entry.snapshot.themeRGB))
            }
    }
}

struct NoraDailyBudgetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: NoraWidgetConstants.widgetKind, provider: NoraDailyBudgetProvider()) { entry in
            NoraDailyBudgetWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Pocketly")
        .description("Budget di oggi e andamento delle spese del mese.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct NoraWidgetBundle: WidgetBundle {
    var body: some Widget { NoraDailyBudgetWidget() }
}

#Preview(as: .systemSmall) { NoraDailyBudgetWidget() } timeline: {
    NoraDailyBudgetEntry(date: .now, snapshot: .example)
}
#Preview(as: .systemMedium) { NoraDailyBudgetWidget() } timeline: {
    NoraDailyBudgetEntry(date: .now, snapshot: .example)
}
#Preview(as: .systemLarge) { NoraDailyBudgetWidget() } timeline: {
    NoraDailyBudgetEntry(date: .now, snapshot: .example)
}
