import SwiftData
import SwiftUI

struct EditWalletView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query private var transactions: [Transaction]
    @Query private var fixedExpenses: [FixedExpense]
    @Query private var futureExpenses: [FutureExpense]

    let wallet: Wallet

    @State private var name: String
    @State private var balanceText: String
    @State private var errorMessage: String?
    @State private var showingBalanceCorrectionAlert = false
    @State private var showingDeleteAlert = false

    init(wallet: Wallet) {
        self.wallet = wallet
        _name = State(initialValue: wallet.displayName)
        _balanceText = State(initialValue: "\(wallet.balance)")
    }

    private var isCashWallet: Bool {
        wallet.kind == .cash
    }

    var body: some View {
        Form {
            Section {
                if isCashWallet {
                    LabeledContent("Nome conto", value: "Contanti")
                } else {
                    TextField("Nome conto", text: $name)
                }

                PocketlyMoneyField(title: "Saldo attuale", text: $balanceText)
            } footer: {
                Text("La modifica del saldo è una correzione manuale e non crea movimenti.")
            }

            Section {
                LabeledContent("Tipo", value: wallet.kindTitle)
                LabeledContent("Stato", value: wallet.isArchived ? "Archiviato" : "Attivo")
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            }

            Section {
                if wallet.isArchived {
                    Button("Ripristina conto") {
                        restoreWallet()
                    }
                } else if !isCashWallet {
                    Button("Archivia conto", role: .destructive) {
                        archiveWallet()
                    }
                }

                if !isCashWallet {
                    Button("Elimina conto", role: .destructive) {
                        showingDeleteAlert = true
                    }
                } else {
                    Text("Contanti è un wallet di sistema e non può essere archiviato o eliminato.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .pocketlyFormStyle()
        .navigationTitle(wallet.displayName)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Chiudi") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Salva") {
                    saveRequested()
                }
            }
        }
        .alert("Confermare correzione saldo?", isPresented: $showingBalanceCorrectionAlert) {
            Button("Annulla", role: .cancel) { }
            Button("Conferma") {
                applyChanges()
            }
        } message: {
            Text("Il saldo del conto verrà aggiornato manualmente senza creare movimenti.")
        }
        .alert("Eliminare conto?", isPresented: $showingDeleteAlert) {
            Button("Annulla", role: .cancel) { }
            Button("Elimina", role: .destructive) {
                deleteWallet()
            }
        } message: {
            Text("Il conto verrà rimosso. I movimenti e lo storico resteranno nell'app, ma non saranno più collegati a questo conto. Questa azione non può essere annullata.")
        }
    }

    private func saveRequested() {
        errorMessage = nil

        guard validatedName() != nil else {
            errorMessage = "Il nome del conto è obbligatorio."
            return
        }

        guard let balance = DecimalInputParser.validatedAmount(from: balanceText) else {
            errorMessage = "Inserisci un saldo valido, con al massimo due decimali."
            return
        }

        if balance != wallet.balance {
            showingBalanceCorrectionAlert = true
        } else {
            applyChanges()
        }
    }

    private func applyChanges() {
        guard let validatedName = validatedName() else {
            errorMessage = "Il nome del conto è obbligatorio."
            return
        }

        guard let balance = DecimalInputParser.validatedAmount(from: balanceText) else {
            errorMessage = "Inserisci un saldo valido, con al massimo due decimali."
            return
        }

        if !isCashWallet {
            wallet.name = validatedName
        }

        wallet.balance = balance
        wallet.currency = NoraDefaults.currency
        wallet.updatedAt = .now
        guard saveWalletChange() else { return }
        dismiss()
    }

    private func archiveWallet() {
        guard !isCashWallet else {
            return
        }

        guard !hasPendingPlans else {
            errorMessage = "Sposta o disattiva le spese pianificate prima di archiviare questo conto."
            return
        }
        wallet.isArchived = true
        wallet.updatedAt = .now
        guard saveWalletChange() else { return }
        dismiss()
    }

    private func restoreWallet() {
        wallet.sortOrder = WalletOrderService.nextSortOrder(in: wallets)
        wallet.isArchived = false
        wallet.updatedAt = .now
        guard saveWalletChange() else { return }
        dismiss()
    }

    private func deleteWallet() {
        guard !isCashWallet else {
            return
        }

        guard !hasPendingPlans, !transactions.contains(where: { $0.wallet?.id == wallet.id }) else {
            errorMessage = "Questo conto è collegato a movimenti o spese pianificate. Archivialo per conservare lo storico."
            return
        }
        let walletID = wallet.id
        let now = Date()

        transactions
            .filter { $0.wallet?.id == walletID }
            .forEach {
                $0.wallet = nil
                $0.updatedAt = now
            }

        fixedExpenses
            .filter { $0.wallet?.id == walletID }
            .forEach {
                $0.wallet = nil
                $0.updatedAt = now
            }

        futureExpenses
            .filter { $0.wallet?.id == walletID }
            .forEach {
                $0.wallet = nil
                $0.updatedAt = now
            }

        modelContext.delete(wallet)
        guard saveWalletChange() else { return }
        dismiss()
    }

    private var hasPendingPlans: Bool {
        fixedExpenses.contains { $0.wallet?.id == wallet.id && $0.status == .active }
            || futureExpenses.contains { $0.wallet?.id == wallet.id && $0.status == .planned }
    }

    private func saveWalletChange() -> Bool {
        do {
            try MonthlySnapshotService().stage(in: modelContext, date: .now)
            try modelContext.save()
            return true
        } catch {
            modelContext.rollback()
            errorMessage = "Non è stato possibile aggiornare il conto. Riprova."
            return false
        }
    }

    private func validatedName() -> String? {
        if isCashWallet {
            return "Contanti"
        }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedName.isEmpty ? nil : trimmedName
    }
}
