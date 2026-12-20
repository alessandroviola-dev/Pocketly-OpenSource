//
//  EditFixedExpenseView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct EditFixedExpenseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var wallets: [Wallet]
    @Query(sort: \MacroCategory.sortOrder) private var macroCategories: [MacroCategory]
    @Query(sort: \SubCategory.sortOrder) private var subCategories: [SubCategory]

    let fixedExpense: FixedExpense

    @State private var name: String
    @State private var amountText: String
    @State private var expectedDayText: String
    @State private var selectedWalletID: UUID?
    @State private var selectedMacroCategoryID: UUID?
    @State private var selectedSubCategoryID: UUID?
    @State private var notificationsEnabled: Bool
    @State private var calendarEnabled: Bool
    @State private var status: FixedExpenseStatus
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var reminderWarning = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    init(fixedExpense: FixedExpense) {
        self.fixedExpense = fixedExpense
        _name = State(initialValue: fixedExpense.name)
        _amountText = State(initialValue: "\(fixedExpense.amount)")
        _expectedDayText = State(initialValue: fixedExpense.expectedDayOfMonth.map(String.init) ?? "")
        _selectedWalletID = State(initialValue: fixedExpense.wallet?.id)
        _selectedMacroCategoryID = State(initialValue: fixedExpense.macroCategory?.id)
        _selectedSubCategoryID = State(initialValue: fixedExpense.subCategory?.id)
        _notificationsEnabled = State(initialValue: fixedExpense.notificationsEnabled)
        _calendarEnabled = State(initialValue: fixedExpense.calendarEnabled)
        _status = State(initialValue: fixedExpense.status)
    }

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
                Picker("Stato", selection: $status) {
                    Text("Attiva").tag(FixedExpenseStatus.active)
                    Text("In pausa").tag(FixedExpenseStatus.paused)
                    Text("Archiviata").tag(FixedExpenseStatus.archived)
                }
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
        .navigationTitle("Modifica spesa fissa")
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
                        await save()
                    }
                }
                .disabled(isSaving)
            }
        }
        .onAppear(perform: normalizeSelections)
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

    private func normalizeSelections() {
        if selectedWallet == nil {
            selectedWalletID = nil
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

    private func save() async {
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

        guard !(notificationsEnabled && status == .active) || expectedDay != nil else {
            errorMessage = "Per attivare le notifiche inserisci un giorno previsto del mese."
            return
        }

        guard !(calendarEnabled && status == .active) || expectedDay != nil else {
            errorMessage = "Per aggiungere la spesa al Calendario inserisci un giorno previsto del mese."
            return
        }

        fixedExpense.name = trimmedName
        fixedExpense.amount = amount
        fixedExpense.expectedDayOfMonth = expectedDay
        fixedExpense.wallet = selectedWallet
        fixedExpense.macroCategory = selectedMacroCategory
        fixedExpense.subCategory = selectedSubCategory
        fixedExpense.notificationsEnabled = notificationsEnabled && status == .active
        fixedExpense.calendarEnabled = calendarEnabled && status == .active
        fixedExpense.status = status
        fixedExpense.updatedAt = .now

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
