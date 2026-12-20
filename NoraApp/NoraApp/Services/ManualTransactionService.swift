import Foundation
import SwiftData

@MainActor
enum ManualTransactionService {
    enum Failure: LocalizedError {
        case automatic, futureDate, invalidAmount, unavailableWallet, persistence

        var errorDescription: String? {
            switch self {
            case .automatic: "Questo movimento è collegato a una spesa pianificata e non può essere modificato qui."
            case .futureDate: "Per un'uscita futura usa le spese previste. Per un movimento già avvenuto, scegli oggi o una data passata."
            case .invalidAmount: "Inserisci un importo positivo con al massimo due decimali."
            case .unavailableWallet: "Seleziona un conto attivo."
            case .persistence: "Non è stato possibile aggiornare il movimento. Nessuna modifica applicata."
            }
        }
    }

    static func canModify(_ transaction: Transaction) -> Bool {
        transaction.linkedFixedExpense == nil && transaction.linkedFutureExpense == nil
    }

    static func save(
        existing: Transaction? = nil, type: TransactionType, amount: Decimal, date: Date,
        wallet: Wallet, macroCategory: MacroCategory?, subCategory: SubCategory?, note: String?,
        context: ModelContext, now: Date = .now, calendar: Calendar = .current
    ) throws {
        if let existing, !canModify(existing) { throw Failure.automatic }
        guard amount > .zero, amount == BudgetCalculator.roundedMoney(amount) else { throw Failure.invalidAmount }
        guard !wallet.isArchived || existing?.wallet?.id == wallet.id else { throw Failure.unavailableWallet }
        guard calendar.startOfDay(for: date) <= calendar.startOfDay(for: now) else { throw Failure.futureDate }

        var changes: [(Date, Decimal)] = [(date, type == .income ? amount : -amount)]
        if let existing {
            changes.append((existing.date, existing.type == .income ? -existing.amount : existing.amount))
            TransactionBalanceService.rollback(type: existing.type, amount: existing.amount, from: existing.wallet, at: now)
            existing.type = type
            existing.amount = amount
            existing.date = date
            existing.wallet = wallet
            existing.macroCategory = macroCategory
            existing.subCategory = subCategory
            existing.note = note
            existing.updatedAt = now
        } else {
            context.insert(Transaction(type: type, amount: amount, date: date, wallet: wallet,
                                       macroCategory: macroCategory, subCategory: subCategory, note: note,
                                       createdAt: now, updatedAt: now))
        }
        TransactionBalanceService.apply(type: type, amount: amount, to: wallet, at: now)
        try commit(context, now: now, calendar: calendar, changes: changes)
    }

    static func delete(_ transaction: Transaction, context: ModelContext, now: Date = .now,
                       calendar: Calendar = .current) throws {
        guard canModify(transaction) else { throw Failure.automatic }
        TransactionBalanceService.rollback(type: transaction.type, amount: transaction.amount, from: transaction.wallet, at: now)
        let reversal = (transaction.date, transaction.type == .income ? -transaction.amount : transaction.amount)
        context.delete(transaction)
        try commit(context, now: now, calendar: calendar, changes: [reversal])
    }

    private static func commit(_ context: ModelContext, now: Date, calendar: Calendar, changes: [(Date, Decimal)]) throws {
        do {
            try MonthlySnapshotService(calendar: calendar).stage(in: context, date: now, changes: changes)
            try context.save()
        } catch {
            context.rollback()
            throw Failure.persistence
        }
    }
}
