import SwiftData
import SwiftUI

struct PurchaseSimulatorView: View {
    @Query private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query private var fixedExpenses: [FixedExpense]
    @Query private var futureExpenses: [FutureExpense]
    @Query private var goals: [Goal]
    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]

    @State private var purchaseName = ""
    @State private var amountText = ""
    @State private var selectedWalletID: UUID?
    @State private var hasDesiredDate = false
    @State private var desiredDate = Date()
    @State private var errorMessage: String?

    private var activeWallets: [Wallet] {
        WalletOrderService.sortedActiveWallets(wallets)
    }

    private var selectedWallet: Wallet? {
        if let selectedWalletID {
            return activeWallets.first { $0.id == selectedWalletID }
        }

        return activeWallets.first { $0.kind == .mainAccount } ?? activeWallets.first
    }

    private var amount: Decimal {
        DecimalInputParser.decimal(from: amountText)
    }

    private var currentResult: BudgetCalculationResult {
        calculate(with: wallets, date: .now)
    }

    private var simulatedWallets: [Wallet] {
        guard amount > .zero, let selectedWallet else {
            return wallets
        }

        return wallets.map { wallet in
            Wallet(
                id: wallet.id,
                name: wallet.name,
                kind: wallet.kind,
                balance: wallet.id == selectedWallet.id ? wallet.balance - amount : wallet.balance,
                currency: wallet.currency,
                sortOrder: wallet.sortOrder,
                isArchived: wallet.isArchived,
                createdAt: wallet.createdAt,
                updatedAt: wallet.updatedAt
            )
        }
    }

    private var simulatedResult: BudgetCalculationResult {
        calculate(with: simulatedWallets, date: hasDesiredDate ? desiredDate : .now)
    }

    private var estimatedWalletBalance: Decimal {
        guard let selectedWallet, amount > .zero else {
            return selectedWallet?.balance ?? .zero
        }

        return BudgetCalculator.roundedMoney(selectedWallet.balance - amount)
    }

    private var isSustainable: Bool {
        amount > .zero
        && selectedWallet.map { $0.balance >= amount } == true
        && simulatedResult.remainingAvailableBudget >= .zero
    }

    var body: some View {
        Form {
            Section("Acquisto") {
                TextField("Nome opzionale", text: $purchaseName)
                PocketlyMoneyField(title: "Costo dell’acquisto", text: $amountText)

                Picker("Conto", selection: $selectedWalletID) {
                    Text("Conto principale").tag(UUID?.none)
                    ForEach(activeWallets) { wallet in
                        Text(walletTitle(wallet)).tag(Optional(wallet.id))
                    }
                }

                Toggle("Data desiderata", isOn: $hasDesiredDate)
                if hasDesiredDate {
                    DatePicker("Data", selection: $desiredDate, in: Calendar.current.startOfDay(for: .now)..., displayedComponents: .date)
                    Text("La stima usa i saldi di oggi e non prevede entrate future.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if amountText.isEmpty {
                Section {
                    Text("Inserisci un importo per simulare.")
                        .foregroundStyle(.secondary)
                }
            } else if amount <= .zero {
                Section {
                    Text(errorMessage ?? "Importo non valido.")
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            } else {
                Section("Scenario") {
                    Label(isSustainable ? "Acquisto sostenibile" : "Disponibilità insufficiente",
                          systemImage: isSustainable ? "checkmark.circle" : "exclamationmark.triangle")
                        .font(.headline).foregroundStyle(isSustainable ? PocketlyUI.incomeGreen : PocketlyUI.expenseRed)
                        .listRowBackground(PocketlyUI.highlight)
                    moneyRow("Budget giornaliero attuale", amount: currentResult.displayDailyBudget)
                    moneyRow("Budget giornaliero dopo acquisto", amount: simulatedResult.displayDailyBudget)
                    moneyRow("Saldo stimato dopo acquisto", amount: estimatedWalletBalance)
                    moneyRow("Importo scoperto", amount: simulatedResult.shortfall)
                }
            }
        }
        .pocketlyFormStyle()
        .navigationTitle("Simulatore")
        .onAppear {
            selectedWalletID = activeWallets.first { $0.kind == .mainAccount }?.id
        }
        .onChange(of: amountText) { _, _ in
            if !amountText.isEmpty, amount <= .zero {
                errorMessage = "L'importo deve essere maggiore di zero."
            }
        }
    }

    private func calculate(with inputWallets: [Wallet], date: Date) -> BudgetCalculationResult {
        BudgetCalculator.calculate(
            BudgetCalculationInput(
                calculationDate: date,
                wallets: inputWallets,
                transactions: transactions,
                fixedExpenses: fixedExpenses,
                futureExpenses: futureExpenses,
                goals: goals,
                minimumThreshold: settings.first?.minimumThreshold ?? .zero,
                firstUseDate: settings.first?.createdAt
            )
        )
    }

    private func walletTitle(_ wallet: Wallet) -> String {
        wallet.displayName
    }

    private func moneyRow(_ title: String, amount: Decimal) -> some View {
        resultRow(title, value: MoneyFormatter.string(amount))
    }

    private func resultRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.semibold)
                .multilineTextAlignment(.trailing)
        }
        .padding(.vertical, 2)
    }
}
