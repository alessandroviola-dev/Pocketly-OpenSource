//
//  TransactionsView.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import SwiftUI
import SwiftData

struct TransactionsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @State private var isAddingTransaction = false
    @State private var editingTransaction: Transaction?
    @State private var transactionToDelete: Transaction?
    @State private var blockedDeletionMessage: String?

    var body: some View {
        let calendar = Calendar.current
        let now = Date.now
        let month = transactions.filter {
            calendar.isDate($0.date, equalTo: now, toGranularity: .month)
                && calendar.startOfDay(for: $0.date) <= now
        }
        let income = month.filter { $0.type == .income }.reduce(Decimal.zero) { $0 + $1.amount }
        let expense = month.filter { $0.type == .expense }.reduce(Decimal.zero) { $0 + $1.amount }
        return List {
            if !transactions.isEmpty {
                PocketlySummary(symbol: "arrow.up.arrow.down", title: "Bilancio del mese", amount: income - expense,
                                detail: "Entrate \(MoneyFormatter.string(income)) · Uscite \(MoneyFormatter.string(expense))")
            }
            if transactions.isEmpty {
                ContentUnavailableView(
                    "Nessun movimento",
                    systemImage: "tray",
                    description: Text("Aggiungi entrate e uscite manuali.")
                )
            } else {
                ForEach(transactions) { transaction in
                    PocketlyMovementRow(transaction: transaction)
                        .padding(.horizontal, 14).padding(.vertical, 2)
                        .pocketlyGlassCard(cornerRadius: 18).pocketlyPlainListRow()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            requestEdit(transaction)
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                requestDelete(transaction)
                            } label: {
                                Label("Elimina", systemImage: "trash")
                            }

                            Button {
                                requestEdit(transaction)
                            } label: {
                                Label("Modifica", systemImage: "pencil")
                            }
                            .tint(PocketlyUI.controlTint)
                        }
                }
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Movimenti")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isAddingTransaction = true
                } label: {
                    Label("Aggiungi", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddingTransaction) {
            NavigationStack {
                NewTransactionView()
            }
        }
        .sheet(item: $editingTransaction) { transaction in
            NavigationStack {
                EditTransactionView(transaction: transaction)
            }
        }
        .alert("Eliminare movimento?", isPresented: deleteConfirmationBinding) {
            Button("Annulla", role: .cancel) {
                transactionToDelete = nil
            }
            Button("Elimina", role: .destructive) {
                deleteSelectedTransaction()
            }
        } message: {
            Text("Questa azione aggiorna il saldo del wallet collegato.")
        }
        .alert("Azione non disponibile", isPresented: blockedDeletionBinding) {
            Button("OK", role: .cancel) {
                blockedDeletionMessage = nil
            }
        } message: {
            Text(blockedDeletionMessage ?? "")
        }
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { transactionToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    transactionToDelete = nil
                }
            }
        )
    }

    private var blockedDeletionBinding: Binding<Bool> {
        Binding(
            get: { blockedDeletionMessage != nil },
            set: { isPresented in
                if !isPresented {
                    blockedDeletionMessage = nil
                }
            }
        )
    }

    private func requestEdit(_ transaction: Transaction) {
        guard ManualTransactionService.canModify(transaction) else {
            blockedDeletionMessage = "Questo movimento è automatico e collegato a una spesa pianificata."
            return
        }

        editingTransaction = transaction
    }

    private func requestDelete(_ transaction: Transaction) {
        guard transaction.linkedFixedExpense == nil else {
            blockedDeletionMessage = "Questo movimento è collegato a una spesa fissa pianificata. Gestiscilo dalla spesa fissa."
            return
        }

        guard transaction.linkedFutureExpense == nil else {
            blockedDeletionMessage = "Questo movimento è collegato a una spesa futura pianificata. Gestiscilo dalla spesa futura."
            return
        }

        transactionToDelete = transaction
    }

    private func deleteSelectedTransaction() {
        guard let transaction = transactionToDelete else {
            return
        }

        transactionToDelete = nil
        do {
            try ManualTransactionService.delete(transaction, context: modelContext)
        } catch {
            blockedDeletionMessage = error.localizedDescription
        }
    }
}
