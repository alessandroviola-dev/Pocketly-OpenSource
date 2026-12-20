#if targetEnvironment(simulator)
import SwiftUI
import SwiftData
import EventKit

@main
struct ReminderProbe: App {
    enum Failure: Error { case expectedFailure }
    var body: some Scene {
        WindowGroup {
            Text("Synthetic calendar test").task {
                let result = URL.documentsDirectory.appending(path: "result")
                do {
                    let outcome = try await run()
                    try outcome.write(to: result, atomically: true, encoding: .utf8)
                } catch { try? "FAIL".write(to: result, atomically: true, encoding: .utf8) }
            }
        }
    }

    @MainActor func run() async throws -> String {
        let notification = LocalNotificationService().reminderContent()
        guard notification.title == "Pocketly", notification.body == "Hai un promemoria per oggi. Apri l’app per i dettagli.",
              notification.userInfo.isEmpty else { return "FAIL notification privacy" }
        let service = CalendarEventService()
        let status = EKEventStore.authorizationStatus(for: .event)
        let date = Date.now.addingTimeInterval(86400 * 4)
        let name = "Fixture \(UUID())"
        guard status == .fullAccess else {
            guard service.save(identifier: nil, title: name, date: date, monthlyDay: nil) == nil else { return "FAIL permission" }
            return status == .denied ? "PASS denied" : status == .writeOnly ? "PASS write-only" : "UNTESTED permission"
        }
        let reader = EKEventStore()
        guard let id = service.save(identifier: nil, title: name, date: date, monthlyDay: nil) else { return "FAIL create" }
        guard let edited = service.save(identifier: id, title: name + " edited", date: date, monthlyDay: nil),
              reader.event(withIdentifier: edited)?.title == "Pocketly — \(name) edited" else { return "FAIL edit" }
        guard service.save(identifier: UUID().uuidString, title: name, date: date, monthlyDay: nil) == nil else { return "FAIL lookup" }
        let predicate = reader.predicateForEvents(withStart: date.addingTimeInterval(-86400), end: date.addingTimeInterval(86400), calendars: nil)
        guard reader.events(matching: predicate).filter({ $0.title.contains(name) }).count == 1 else { return "FAIL duplicate" }
        guard service.removeSavedEvent(edited, repeating: false), EKEventStore().event(withIdentifier: edited) == nil else { return "FAIL delete" }
        guard let recurring = service.save(identifier: nil, title: name, date: nil, monthlyDay: 31),
              let updated = service.save(identifier: recurring, title: name + " edited", date: nil, monthlyDay: 30),
              service.removeSavedEvent(updated, repeating: true) else { return "FAIL series" }
        let model = try ModelContainer(for: FixedExpense.self, Transaction.self, Wallet.self, FutureExpense.self,
            Goal.self, MacroCategory.self, SubCategory.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = model.mainContext
        let rule = FixedExpense(name: name, amount: 1, expectedDayOfMonth: 31, calendarEnabled: true)
        context.insert(rule)
        var cancelled = false
        do {
            _ = try await ReminderCommit.save(rule, context: context, calendar: service, title: name, monthlyDay: 31,
                schedule: { .scheduled }, cancel: { cancelled = true }, persist: { _ in throw Failure.expectedFailure })
            return "FAIL rollback"
        } catch Failure.expectedFailure {}
        guard !cancelled, try context.fetchCount(FetchDescriptor<FixedExpense>()) == 0 else { return "FAIL side effects" }
        let future = FutureExpense(name: name, amount: 1, expectedDate: date, calendarEnabled: true)
        context.insert(future)
        var saves = 0
        let synced = try await ReminderCommit.save(future, context: context, calendar: service, title: name,
            date: date, schedule: { .scheduled }, cancel: {}, persist: { context in
                saves += 1
                if saves == 2 { throw Failure.expectedFailure }
                try context.save()
            })
        reader.reset()
        let after = reader.predicateForEvents(withStart: date.addingTimeInterval(-86400), end: date.addingTimeInterval(86400), calendars: nil)
        guard saves == 2, !synced else { return "FAIL compensation stage \(saves)" }
        guard future.calendarEventIdentifier == nil else { return "FAIL link rollback" }
        guard !reader.events(matching: after).contains(where: { $0.title.contains(name) }) else { return "FAIL orphan" }
        return "PASS full create edit missing duplicate delete series rollback compensation notifications"
    }
}
#endif
