import SwiftData
import SwiftUI

struct NewWalletView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]

    @State private var name = ""
    @State private var balanceText = ""
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                TextField("Nome conto", text: $name)

                PocketlyMoneyField(title: "Saldo iniziale", text: $balanceText)
            } footer: {
                Text("Il conto apparirà nella Home e nell’elenco dei conti. Non vengono creati movimenti.")
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            }
        }
        .pocketlyFormStyle()
        .navigationTitle("Nuovo conto")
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
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Il nome del conto è obbligatorio."
            return
        }

        guard let balance = DecimalInputParser.validatedAmount(from: balanceText, emptyIsZero: true) else {
            errorMessage = "Inserisci un saldo valido, con al massimo due decimali."
            return
        }

        let now = Date()
        let wallet = Wallet(
            name: trimmedName,
            kind: .custom,
            balance: balance,
            currency: NoraDefaults.currency,
            sortOrder: WalletOrderService.nextSortOrder(in: wallets),
            createdAt: now,
            updatedAt: now
        )

        modelContext.insert(wallet)
        do {
            try MonthlySnapshotService().stage(in: modelContext, date: .now)
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = "Non è stato possibile salvare il conto. Riprova."
            return
        }
        dismiss()
    }
}
