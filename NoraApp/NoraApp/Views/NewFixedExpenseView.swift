//
//  NewFixedExpenseView.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import SwiftUI
import SwiftData

struct NewFixedExpenseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var wallets: [Wallet]
    @Query(sort: \MacroCategory.sortOrder) private var macroCategories: [MacroCategory]
    @Query(sort: \SubCategory.sortOrder) private var subCategories: [SubCategory]

    @State private var name = ""
    @State private var amountText = ""
    @State private var expectedDayText = ""
    @State private var selectedWalletID: UUID?
    @State private var selectedMacroCategoryID: UUID?
    @State private var selectedSubCategoryID: UUID?
    @State private var notificationsEnabled = false
    @State private var calendarEnabled = false
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var reminderWarning = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    private var activeWallets: [Wallet] {
        WalletOrderService.sortedActiveWallets(wallets)
    }

    private var selectedWallet: Wallet? {
        guard let selectedWalletID else {
            return nil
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
                TextField("Nome", text: $name)

                PocketlyMoneyField(title: "Importo mensile", text: $amountText)

                TextField("Giorno previsto del mese", text: Binding(
                    get: { expectedDayText },
                    set: { expectedDayText = $0.filter(\.isNumber) }
                ))
                .keyboardType(.numberPad)
            }

            Section {
                Picker("Conto previsto", selection: walletSelection) {
                    Text("Nessuno").tag(UUID?.none)
                    ForEach(activeWallets) { wallet in
                        Text(walletTitle(wallet)).tag(Optional(wallet.id))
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
                Toggle("Notifiche", isOn: $notificationsEnabled)
                Toggle("Aggiungi al Calendario", isOn: $calendarEnabled)
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            }
        }
        .pocketlyFormStyle()
        .interactiveDismissDisabled(isSaving)
        .alert("Dati salvati, promemoria da verificare", isPresented: $reminderWarning) {
            Button("OK") { dismiss() }
        } message: {
            Text("Verifica la data, le notifiche e l’accesso completo al Calendario nelle Impostazioni di iOS. Controlla gli eventi esistenti prima di riprovare da Modifica.")
        }
        .navigationTitle("Nuova spesa fissa")
        .onChange(of: notificationsEnabled) { _, newValue in
            requestNotificationPermissionIfNeeded(newValue)
        }
        .onChange(of: calendarEnabled) { _, newValue in
            requestCalendarPermissionIfNeeded(newValue)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annulla") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Salva") {
                    Task {
                        await saveFixedExpense()
                    }
                }
                .disabled(isSaving)
            }
        }
    }

    private var walletSelection: Binding<UUID?> {
        Binding(
            get: { selectedWalletID },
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

    private func resetSubCategoryIfNeeded() {
        guard
            let selectedSubCategoryID,
            !filteredSubCategories.contains(where: { $0.id == selectedSubCategoryID })
        else {
            return
        }

        self.selectedSubCategoryID = nil
    }

    private func saveFixedExpense() async {
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = DecimalInputParser.decimal(from: amountText)

        guard !trimmedName.isEmpty else {
            errorMessage = "Inserisci un nome."
            return
        }

        guard amount > .zero else {
            errorMessage = "Inserisci un importo maggiore di 0."
            return
        }

        let expectedDay = Int(expectedDayText)
        if !expectedDayText.isEmpty, expectedDay.map({ (1...31).contains($0) }) != true {
            errorMessage = "Il giorno deve essere tra 1 e 31."
            return
        }

        guard !notificationsEnabled || expectedDay != nil else {
            errorMessage = "Per attivare le notifiche inserisci un giorno previsto del mese."
            return
        }

        guard !calendarEnabled || expectedDay != nil else {
            errorMessage = "Per aggiungere la spesa al Calendario inserisci un giorno previsto del mese."
            return
        }

        let now = Date()
        let fixedExpense = FixedExpense(
            name: trimmedName,
            amount: amount,
            frequency: .monthly,
            expectedDayOfMonth: expectedDay,
            wallet: selectedWallet,
            macroCategory: selectedMacroCategory,
            subCategory: selectedSubCategory,
            notificationsEnabled: notificationsEnabled,
            calendarEnabled: calendarEnabled,
            status: .active,
            createdAt: now,
            updatedAt: now
        )

        modelContext.insert(fixedExpense)
        do {
            let synced = try await ReminderCommit.save(fixedExpense, context: modelContext, calendar: calendarService,
                title: fixedExpense.name, monthlyDay: fixedExpense.expectedDayOfMonth,
                schedule: { await notificationService.scheduleFixedExpense(fixedExpense) },
                cancel: { notificationService.cancelFixedExpense(id: fixedExpense.id) })
            if synced { dismiss() } else { reminderWarning = true }
        } catch {
            errorMessage = "Salvataggio non riuscito. Nessuna modifica applicata."
        }
    }

    private func requestNotificationPermissionIfNeeded(_ enabled: Bool) {
        guard enabled else {
            return
        }

        Task {
            guard await notificationService.requestAuthorizationIfNeeded() else {
                notificationsEnabled = false
                errorMessage = "Le notifiche sono disattivate nelle impostazioni di iOS."
                return
            }
        }
    }

    private func requestCalendarPermissionIfNeeded(_ enabled: Bool) {
        guard enabled else {
            return
        }

        Task {
            guard await calendarService.requestAuthorizationIfNeeded() else {
                calendarEnabled = false
                errorMessage = "Per aggiornare e rimuovere i tuoi eventi, consenti l’accesso completo al Calendario nelle Impostazioni di iOS."
                return
            }
        }
    }

    private func walletTitle(_ wallet: Wallet) -> String {
        wallet.displayName
    }
}
