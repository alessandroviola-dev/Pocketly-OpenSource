import Foundation

enum NoraWidgetSnapshotStore {
    // A legacy false privacy flag was the onboarding default, not evidence of consent.
    private static let consentKey = "pocketly.widget.explicitVisibility.v1"
    private static var shared: UserDefaults? {
        guard let group = NoraWidgetConstants.appGroupIdentifier,
              FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else { return nil }
        return UserDefaults(suiteName: group)
    }
    static var consent: Bool {
        get { shared?.bool(forKey: consentKey) == true }
        set { shared?.set(newValue, forKey: consentKey) }
    }

    private static var file: URL? {
        guard let group = NoraWidgetConstants.appGroupIdentifier else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
            .appendingPathComponent("pocketly-widget-v2.json")
    }

    static func load(at date: Date, calendar: Calendar) -> NoraWidgetSnapshot? {
        loadStored()?.visible(at: date, consent: consent, calendar: calendar)
    }

    static func loadStored() -> NoraWidgetSnapshot? {
        guard let file, let data = try? Data(contentsOf: file) else { return nil }
        return try? JSONDecoder().decode(NoraWidgetSnapshot.self, from: data)
    }

    static func save(_ snapshot: NoraWidgetSnapshot) throws {
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        removeLegacySnapshot()
        do {
            let data = try JSONEncoder().encode(snapshot)
            try data.write(to: file, options: [.atomic, .completeFileProtection])
            var url = file
            var attributes = URLResourceValues()
            attributes.isExcludedFromBackup = true
            try url.setResourceValues(attributes)
        } catch {
            // Never retain an older, potentially visible snapshot after a failed privacy change.
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    static func clear() throws {
        consent = false
        try discardSnapshot()
    }

    static func discardSnapshot() throws {
        removeLegacySnapshot()
        guard let file else { throw CocoaError(.fileNoSuchFile) }
        do { try FileManager.default.removeItem(at: file) }
        catch CocoaError.fileNoSuchFile { return }
    }

    private static func removeLegacySnapshot() {
        shared?.removeObject(forKey: NoraWidgetConstants.snapshotDefaultsKey)
    }
}
