import Foundation

/// The private/empty states carry no financial payload, not even account names or progress.
struct NoraWidgetSnapshot: Codable, Equatable {
    struct Summary: Codable, Equatable {
        let daily: String
        let remaining: String
        let spent: String
        let limit: String
        let progress: Double
        let days: Int
        let firstBalance: String?
    }

    let updated: Date
    // Optional on disk so older snapshots decode; their unknown budget context is stale.
    let calendarContext: String?
    let themeRGB: Int
    let configured: Bool
    let summary: Summary?

    static func make(updated: Date, themeRGB: Int, privacy: Bool, calendar: Calendar = .current,
                     summary: () -> Summary) -> Self {
        Self(updated: updated, calendarContext: context(for: calendar), themeRGB: themeRGB, configured: true,
             summary: privacy ? nil : summary())
    }

    func isCurrent(at date: Date, calendar: Calendar = .current) -> Bool {
        calendarContext == Self.context(for: calendar) && updated <= date && calendar.isDate(updated, inSameDayAs: date)
    }

    private static func context(for calendar: Calendar) -> String {
        "\(calendar.identifier)|\(calendar.timeZone.identifier)"
    }

    // Bound reload requests when reopening unchanged; changed/missing snapshots bypass this limit.
    func matchesStored(_ stored: Self?, at date: Date, calendar: Calendar) -> Bool {
        guard let stored, stored.configured == configured, stored.themeRGB == themeRGB,
              stored.summary == summary else { return false }
        return summary == nil || stored.isCurrent(at: date, calendar: calendar)
    }

    static func shouldRequestRecovery(lastRequest: ContinuousClock.Instant?, now: ContinuousClock.Instant) -> Bool {
        guard let lastRequest else { return true }
        return lastRequest.duration(to: now) >= .seconds(60)
    }

    func expiry(at date: Date, calendar: Calendar) -> Date? {
        guard summary != nil, isCurrent(at: date, calendar: calendar) else { return nil }
        return calendar.dateInterval(of: .day, for: date)?.end
    }

    func visible(at date: Date, consent: Bool, calendar: Calendar = .current) -> Self {
        guard consent && isCurrent(at: date, calendar: calendar) else {
            return Self(updated: updated, calendarContext: calendarContext, themeRGB: themeRGB, configured: configured, summary: nil)
        }
        return self
    }

    static var empty: Self { Self(updated: .now, calendarContext: nil, themeRGB: 0xD61740, configured: false, summary: nil) }

    static var example: Self {
        make(updated: .now, themeRGB: 0xD61740, privacy: false) {
            Summary(daily: "80,77 €", remaining: "1.050,00 €", spent: "452,00 €", limit: "1.502,00 €",
                    progress: 0.30, days: 13, firstBalance: "2.560,00 €")
        }
    }
}
