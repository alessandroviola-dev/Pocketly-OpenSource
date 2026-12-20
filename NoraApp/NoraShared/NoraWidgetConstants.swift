import Foundation

enum NoraWidgetConstants {
    static let appGroupIdentifier: String? = {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "PocketlyAppGroup") as? String,
              value.hasPrefix("group."), !value.contains("$(") else { return nil }
        return value
    }()
    static let snapshotDefaultsKey = "nora.widget.snapshot.v1"
    static let widgetKind = "NoraDailyBudgetWidget"
}
