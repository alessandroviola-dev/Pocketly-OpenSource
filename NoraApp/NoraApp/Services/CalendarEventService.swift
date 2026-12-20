import EventKit
import Foundation
import SwiftData

extension Notification.Name {
    static let pocketlyCalendarCleanupFailed = Notification.Name("PocketlyCalendarCleanupFailed")
}

@MainActor
struct CalendarEventService {
    private let store = EKEventStore()
    private let calendar = Calendar.current
    private static let pendingKey = "Pocketly.pendingCalendarRemovals.v1"
    private static var pending: [String: Bool] {
        get { UserDefaults.standard.dictionary(forKey: pendingKey) as? [String: Bool] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: pendingKey) }
    }

    func requestAuthorizationIfNeeded() async -> Bool {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: return true
        case .notDetermined, .writeOnly:
            _ = try? await store.requestFullAccessToEvents()
            return EKEventStore.authorizationStatus(for: .event) == .fullAccess
        default: return false
        }
    }

    private func owned(_ identifier: String) -> EKEvent? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess,
              let event = store.event(withIdentifier: identifier),
              CalendarSafety.owned(title: event.title, notes: event.notes),
              event.calendar.allowsContentModifications else { return nil }
        return event
    }

    // Never replace a missing/inaccessible event: a sync or permission change can be temporary.
    func save(identifier: String?, title: String, date: Date?, monthlyDay: Int?) -> String? {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else { return nil }
        if let monthlyDay, !(1...31).contains(monthlyDay) { return nil }
        let event: EKEvent
        if let identifier {
            guard let existing = owned(identifier) else { return nil }
            event = existing
        } else {
            guard let destination = store.defaultCalendarForNewEvents, destination.allowsContentModifications else { return nil }
            event = EKEvent(eventStore: store)
            event.calendar = destination
        }
        let start: Date?
        if let day = monthlyDay {
            start = CalendarSafety.next(day: day, now: .now, calendar: calendar)
            // Select the last valid candidate in each month, including short February.
            let days = (min(28, day)...day).map { NSNumber(value: $0) }
            event.recurrenceRules = [EKRecurrenceRule(recurrenceWith: .monthly, interval: 1,
                daysOfTheWeek: nil, daysOfTheMonth: days, monthsOfTheYear: nil, weeksOfTheYear: nil,
                daysOfTheYear: nil, setPositions: [-1], end: nil)]
        } else {
            start = date.flatMap { calendar.date(bySettingHour: 9, minute: 0, second: 0, of: $0) }
            event.recurrenceRules = nil
        }
        guard let start, start > .now else { store.reset(); return nil }
        event.title = "Pocketly — \(title)"
        event.notes = CalendarSafety.marker
        event.startDate = start
        event.endDate = start.addingTimeInterval(1800)
        do {
            try store.save(event, span: monthlyDay == nil ? .thisEvent : .futureEvents, commit: true)
            return event.eventIdentifier
        } catch { store.reset(); return nil }
    }

    @discardableResult
    func removeSavedEvent(_ identifier: String, repeating: Bool, queueOnFailure: Bool = true) -> Bool {
        if queueOnFailure { Self.pending[identifier] = repeating }
        guard let event = owned(identifier) else { return false }
        do {
            try store.remove(event, span: repeating ? .futureEvents : .thisEvent, commit: true)
            Self.pending.removeValue(forKey: identifier)
            return true
        } catch { store.reset(); return false }
    }

    func retryRemovals() -> Bool {
        for (id, repeating) in Self.pending { removeSavedEvent(id, repeating: repeating) }
        return Self.pending.isEmpty
    }
}

@MainActor
protocol ReminderOwner: PersistentModel {
    var calendarEventIdentifier: String? { get set }
    var calendarEnabled: Bool { get set }
    var notificationsEnabled: Bool { get set }
}
extension FixedExpense: ReminderOwner {}
extension FutureExpense: ReminderOwner {}
extension Goal: ReminderOwner {}

@MainActor
enum ReminderCommit {
    // No suspension or OS writes while the edited financial model is unsaved.
    static func save<T: ReminderOwner>(_ item: T, context: ModelContext, calendar: CalendarEventService,
                                       title: String, date: Date? = nil, monthlyDay: Int? = nil,
                                       schedule: () async -> LocalNotificationSchedulingResult,
                                       cancel: () -> Void,
                                       persist: (ModelContext) throws -> Void = { try $0.save() }) async throws -> Bool {
        let old = item.calendarEventIdentifier
        do { try persist(context) } catch { context.rollback(); throw error }
        var ok = true
        if item.calendarEnabled {
            if await calendar.requestAuthorizationIfNeeded(), item.modelContext != nil, !item.isDeleted,
               let id = calendar.save(identifier: old, title: title, date: date, monthlyDay: monthlyDay) {
                if id != old {
                    item.calendarEventIdentifier = id
                    do { try persist(context) } catch {
                        context.rollback()
                        // SwiftData rollback may leave a registered model's in-memory
                        // properties dirty until refetched. Explicitly unlink a compensated create.
                        if old == nil {
                            calendar.removeSavedEvent(id, repeating: item is FixedExpense)
                            item.calendarEventIdentifier = nil
                            item.calendarEnabled = false
                        } else {
                            // EventKit may assign a new ID when splitting a series.
                            item.calendarEventIdentifier = id
                        }
                        do { try context.save() } catch { context.rollback() }
                        ok = false
                    }
                }
            } else {
                // A failed new request is not an active event. Keep the ID of an
                // existing inaccessible event so that retry cannot create a duplicate.
                if old == nil, item.modelContext != nil, !item.isDeleted {
                    item.calendarEnabled = false
                    do { try persist(context) } catch { context.rollback() }
                }
                ok = false
            }
        } else if let old {
            // While the model still exists it owns the retry; never queue a delete
            // that might run after the user re-enables this same event.
            if calendar.removeSavedEvent(old, repeating: item is FixedExpense, queueOnFailure: false) {
                item.calendarEventIdentifier = nil
                do { try persist(context) } catch { context.rollback(); ok = false }
            } else { ok = false }
        }
        guard item.modelContext != nil, !item.isDeleted else { return false }
        if item.notificationsEnabled {
            if await schedule() != .scheduled {
                item.notificationsEnabled = false
                do { try context.save() } catch { context.rollback() }
                ok = false
            }
        } else { cancel() }
        return ok
    }
}
