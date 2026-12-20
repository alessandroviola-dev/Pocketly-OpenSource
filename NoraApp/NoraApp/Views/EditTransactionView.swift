//
//  EditTransactionView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct EditTransactionView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var wallets: [Wallet]
    @Query(sort: \MacroCategory.sortOrder) private var macroCategories: [MacroCategory]
    @Query(sort: \SubCategory.sortOrder) private var subCategories: [SubCategory]

    let transaction: Transaction

    @State private var transactionType: TransactionType
    @State private var amountText: String
    @State private var date: Date
    @State private var selectedWalletID: UUID?
    @State private var selectedMacroCategoryID: UUID?
    @State private var selectedSubCategoryID: UUID?
    @State private var note: String
    @State private var errorMessage: String?

    init(transaction: Transaction) {
        self.transaction = transaction
        _transactionType = State(initialValue: transaction.type)
        _amountText = State(initialValue: "\(transaction.amount)")
        _date = State(initialValue: transaction.date)
        _selectedWalletID = State(initialValue: transaction.wallet?.id)
        _selectedMacroCategoryID = State(initialValue: transaction.macroCategory?.id)
        _selectedSubCategoryID = State(initialValue: transaction.subCategory?.id)
        _note = State(initialValue: transaction.note ?? "")
    }

    private var activeWallets: [Wallet] {
        let active = WalletOrderService.sortedActiveWallets(wallets)
        guard let original = transaction.wallet, original.isArchived else { return active }
        return active + [original]
    }

    private var selectedWallet: Wallet? {
        guard let selectedWalletID else {
            return activeWallets.first
        }

        return activeWallets.first { $0.id == selectedWalletID }
    }

    private var activeMacroCategories: [MacroCategory] {
        macroCategories.filter { !$0.isArchived }
    }

    private var selectedMacroCategory: MacroCategory? {
        guard let selectedMacroCategoryID else {
            return nil
        }

        return activeMacroCategories.first { $0.id == selectedMacroCategoryID }
    }

    private var filteredSubCategories: [SubCategory] {
        guard let selectedMacroCategory else {
            return []
        }

        return subCategories.filter {
            !$0.isArchived && $0.macroCategory.id == selectedMacroCategory.id
        }
    }

    private var selectedSubCategory: SubCategory? {
        guard let selectedSubCategoryID else {
            return nil
        }

        return filteredSubCategories.first { $0.id == selectedSubCategoryID }
    }

    var body: some View {
        Form {
            Section {
                Picker("Tipo", selection: $transactionType) {
                    Text("Uscita").tag(TransactionType.expense)
                    Text("Entrata").tag(TransactionType.income)
                }
                .pickerStyle(.segmented)

                PocketlyMoneyField(title: "Importo", text: $amountText)

                DatePicker("Data", selection: $date, in: ...Date.now, displayedComponents: .date)
            }

            Section {
                if activeWallets.isEmpty {
                    Text("Nessun wallet disponibile")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Conto", selection: walletSelection) {
                        ForEach(activeWallets) { wallet in
                            Text(walletTitle(wallet)).tag(Optional(wallet.id))
                        }
                    }
                }
            }

            Section {
                Picker("Macrocategoria", selection: macroCategorySelection) {
                    Text("Nessuna").tag(UUID?.none)
                    ForEach(activeMacroCategories) { category in
                        Text(category.name).tag(Optional(category.id))
                    }
                }

                Picker("Sottocategoria", selection: subCategorySelection) {
                    Text("Nessuna").tag(UUID?.none)
                    ForEach(filteredSubCategories) { subCategory in
                        Text(subCategory.name).tag(Optional(subCategory.id))
                    }
                }
                .disabled(selectedMacroCategory == nil || filteredSubCategories.isEmpty)
            }

            Section {
                TextField("Nota", text: $note, axis: .vertical)
                    .lineLimit(2...4)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            }
        }
        .pocketlyFormStyle()
        .navigationTitle("Modifica movimento")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annulla") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Salva") {
                    save()
                }
            }
        }
        .onAppear(perform: normalizeSelections)
    }

    private var walletSelection: Binding<UUID?> {
        Binding(
            get: { selectedWallet?.id },
            set: { selectedWalletID = $0 }
        )
    }

    private var macroCategorySelection: Binding<UUID?> {
        Binding(
            get: { selectedMacroCategoryID },
            set: { newValue in
                selectedMacroCategoryID = newValue
                resetSubCategoryIfNeeded()
            }
        )
    }

    private var subCategorySelection: Binding<UUID?> {
        Binding(
            get: { selectedSubCategoryID },
            set: { selectedSubCategoryID = $0 }
        )
    }

    private func normalizeSelections() {
        if selectedWallet == nil {
            selectedWalletID = activeWallets.first?.id
        }

        if selectedMacroCategory == nil {
            selectedMacroCategoryID = nil
            selectedSubCategoryID = nil
        } else {
            resetSubCategoryIfNeeded()
        }
    }

    private func resetSubCategoryIfNeeded() {
        guard
            let selectedSubCategoryID,
            !filteredSubCategories.contains(where: { $0.id == selectedSubCategoryID })
        else {
            return
        }

        self.selectedSubCategoryID = nil
    }

    private func save() {
        errorMessage = nil

        let amount = DecimalInputParser.decimal(from: amountText)
        guard amount > .zero else {
            errorMessage = "Inserisci un importo maggiore di 0."
            return
        }

        guard let wallet = selectedWallet else {
            errorMessage = "Seleziona un wallet."
            return
        }

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try ManualTransactionService.save(
                existing: transaction, type: transactionType, amount: amount, date: date, wallet: wallet,
                macroCategory: selectedMacroCategory, subCategory: selectedSubCategory,
                note: trimmedNote.isEmpty ? nil : trimmedNote, context: modelContext
            )
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func walletTitle(_ wallet: Wallet) -> String {
        wallet.displayName
    }
}
