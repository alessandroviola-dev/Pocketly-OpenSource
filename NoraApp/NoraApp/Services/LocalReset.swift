import SwiftData

@MainActor
enum LocalReset {
    enum Failure: Error { case widget }

    // Invoked only after destructive confirmation. Fetch the entire store rather than
    // relying on a potentially incomplete SwiftUI query result. No external deletes
    // until the local commit succeeds; widget revocation fails closed.
    static func run(in context: ModelContext, clearWidget: () -> Bool,
                    save: (ModelContext) throws -> Void = { try $0.save() },
                    cleanup: ([String], [String]) -> Void) throws {
        guard clearWidget() else { throw Failure.widget }
        do {
            let fixed = try context.fetch(FetchDescriptor<FixedExpense>())
            let future = try context.fetch(FetchDescriptor<FutureExpense>())
            let goals = try context.fetch(FetchDescriptor<Goal>())
            let repeating = fixed.compactMap(\.calendarEventIdentifier)
            let single = future.compactMap(\.calendarEventIdentifier) + goals.compactMap(\.calendarEventIdentifier)
            try context.fetch(FetchDescriptor<MonthlySnapshot>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<Transaction>()).forEach(context.delete)
            fixed.forEach(context.delete)
            future.forEach(context.delete)
            goals.forEach(context.delete)
            try context.fetch(FetchDescriptor<SubCategory>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<MacroCategory>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<Wallet>()).forEach(context.delete)
            try context.fetch(FetchDescriptor<AppSettings>()).forEach(context.delete)
            try save(context)
            cleanup(repeating, single)
        } catch {
            context.rollback()
            throw error
        }
    }
}
