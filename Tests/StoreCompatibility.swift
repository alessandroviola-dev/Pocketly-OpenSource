import Foundation
import SwiftData

@main @MainActor
struct StoreCompatibility {
    enum Failure: Error { case incompatible }
    static func main() throws {
        let mode = CommandLine.arguments[1]
        let url = URL(fileURLWithPath: CommandLine.arguments[2])
        let create = mode == "create"
        guard FileManager.default.fileExists(atPath: url.path) != create else { throw Failure.incompatible }
        let config = ModelConfiguration(url: url, allowsSave: create, cloudKitDatabase: .none)
        let store = try ModelContainer(for: Wallet.self, Transaction.self, FixedExpense.self, FutureExpense.self,
                                       Goal.self, MonthlySnapshot.self, MacroCategory.self, SubCategory.self,
                                       AppSettings.self, configurations: config)
        let context = store.mainContext
        if create {
            let wallet = Wallet(name: "Fixture", kind: .mainAccount, balance: 75)
            context.insert(wallet)
            context.insert(AppSettings(onboardingCompleted: true))
            let rule = FixedExpense(name: "Example", amount: 25, wallet: wallet)
            context.insert(rule)
            context.insert(Transaction(type: .expense, amount: 25, wallet: wallet, linkedFixedExpense: rule))
            context.insert(MonthlySnapshot(year: 2026, month: 1, openingTotalBalance: 100))
            try context.save()
        } else {
            let wallets = try context.fetch(FetchDescriptor<Wallet>())
            let transactions = try context.fetch(FetchDescriptor<Transaction>())
            let settings = try context.fetch(FetchDescriptor<AppSettings>())
            let rules = try context.fetch(FetchDescriptor<FixedExpense>())
            let history = try context.fetch(FetchDescriptor<MonthlySnapshot>())
            _ = try context.fetch(FetchDescriptor<Goal>())
            _ = try context.fetch(FetchDescriptor<FutureExpense>())
            _ = try context.fetch(FetchDescriptor<MacroCategory>())
            _ = try context.fetch(FetchDescriptor<SubCategory>())
            guard !wallets.isEmpty, settings.contains(where: { $0.onboardingCompleted }) else { throw Failure.incompatible }
            if mode == "verify" {
                guard wallets.count == 1, wallets.first?.balance == 75, transactions.count == 1,
                      transactions.first?.amount == 25, transactions.first?.wallet?.id == wallets.first?.id,
                      rules.count == 1, transactions.first?.linkedFixedExpense?.id == rules.first?.id,
                      history.first?.openingTotalBalance == 100 else { throw Failure.incompatible }
            }
        }
    }
}
