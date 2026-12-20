//
//  OnboardingView.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import SwiftUI
import SwiftData

struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var wallets: [Wallet]
    @Query private var macroCategories: [MacroCategory]

    let existingSettings: AppSettings?

    @State private var mainAccountBalance = ""
    @State private var cashBalance = ""
    @State private var minimumThreshold = ""
    @State private var faceIDEnabled = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    PocketlyIntro(symbol: "wallet.bifold", title: "Il tuo budget quotidiano",
                                  detail: "Inserisci i saldi di oggi e l’importo da tenere da parte.")
                        .listRowBackground(Color.clear)
                }

                Section {
                    PocketlyMoneyField(title: "Conto principale", text: $mainAccountBalance)
                    PocketlyMoneyField(title: "Contanti", text: $cashBalance)
                    PocketlyMoneyField(title: "Soglia minima", text: $minimumThreshold)
                }

                Section {
                    Toggle(isOn: $faceIDEnabled) { Label("Proteggi con Face ID", systemImage: "faceid") }
                }

                Section {
                    if let errorMessage {
                        Text(errorMessage).font(.footnote).foregroundStyle(PocketlyUI.expenseRed)
                    }
                    Button("Inizia con Pocketly") {
                        saveOnboarding()
                    }
                    .buttonStyle(PocketlyPrimaryButtonStyle())
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
            }
            .pocketlyFormStyle()
            .navigationTitle("Pocketly")
            .onAppear(perform: loadExistingValues)
        }
    }

    private func loadExistingValues() {
        guard
            mainAccountBalance.isEmpty,
            cashBalance.isEmpty,
            minimumThreshold.isEmpty
        else {
            return
        }

        if let mainAccount = wallets.first(where: { $0.kind == .mainAccount && !$0.isArchived }) {
            mainAccountBalance = "\(mainAccount.balance)"
        }

        if let cash = wallets.first(where: { $0.kind == .cash && !$0.isArchived }) {
            cashBalance = "\(cash.balance)"
        }

        if let existingSettings {
            minimumThreshold = "\(existingSettings.minimumThreshold)"
            faceIDEnabled = existingSettings.faceIDEnabled
        }
    }

    private func saveOnboarding() {
        guard !faceIDEnabled || BiometricAuthService().isAvailable else {
            errorMessage = "Configura un codice di sblocco sull’iPhone prima di attivare la protezione."
            return
        }
        let now = Date()
        guard let mainBalance = DecimalInputParser.validatedAmount(from: mainAccountBalance, emptyIsZero: true),
              let cash = DecimalInputParser.validatedAmount(from: cashBalance, emptyIsZero: true), cash >= .zero,
              let threshold = DecimalInputParser.validatedAmount(from: minimumThreshold, emptyIsZero: true), threshold >= .zero else {
            errorMessage = "Controlla gli importi: usa al massimo due decimali. Contanti e soglia non possono essere negativi."
            return
        }

        upsertWallet(kind: .mainAccount, name: "Conto principale", balance: mainBalance, now: now)
        upsertWallet(kind: .cash, name: "Contanti", balance: cash, now: now)
        upsertSettings(minimumThreshold: threshold, now: now)

        DefaultCategorySeeder.seedIfNeeded(
            existingMacroCategories: macroCategories,
            modelContext: modelContext
        )

        do {
            try modelContext.save()
            errorMessage = nil
        } catch {
            modelContext.rollback()
            errorMessage = "Non è stato possibile completare la configurazione. Riprova."
        }
    }

    private func upsertWallet(kind: WalletKind, name: String, balance: Decimal, now: Date) {
        if let wallet = wallets.first(where: { $0.kind == kind && !$0.isArchived }) {
            wallet.name = name
            wallet.balance = balance
            wallet.currency = NoraDefaults.currency
            wallet.updatedAt = now
        } else {
            modelContext.insert(
                Wallet(
                    name: name,
                    kind: kind,
                    balance: balance,
                    currency: NoraDefaults.currency,
                    sortOrder: WalletOrderService.defaultSortOrder(for: kind, in: wallets),
                    createdAt: now,
                    updatedAt: now
                )
            )
        }
    }

    private func upsertSettings(minimumThreshold: Decimal, now: Date) {
        if let settings = existingSettings {
            settings.minimumThreshold = minimumThreshold
            settings.currency = NoraDefaults.currency
            settings.faceIDEnabled = faceIDEnabled
            settings.widgetPrivacyEnabled = true
            settings.onboardingCompleted = true
            settings.updatedAt = now
        } else {
            modelContext.insert(
                AppSettings(
                    minimumThreshold: minimumThreshold,
                    currency: NoraDefaults.currency,
                    faceIDEnabled: faceIDEnabled,
                    widgetPrivacyEnabled: true,
                    onboardingCompleted: true,
                    createdAt: now,
                    updatedAt: now
                )
            )
        }
    }
}
