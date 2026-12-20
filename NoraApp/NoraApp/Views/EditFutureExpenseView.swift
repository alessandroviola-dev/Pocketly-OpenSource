//
//  EditFutureExpenseView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct EditFutureExpenseView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var wallets: [Wallet]
    @Query(sort: \MacroCategory.sortOrder) private var macroCategories: [MacroCategory]
    @Query(sort: \SubCategory.sortOrder) private var subCategories: [SubCategory]

    let futureExpense: FutureExpense

    @State private var name: String
    @State private var amountText: String
    @State private var expectedDate: Date
    @State private var selectedWalletID: UUID?
    @State private var selectedMacroCategoryID: UUID?
    @State private var selectedSubCategoryID: UUID?
    @State private var status: FutureExpenseStatus
    @State private var notificationsEnabled: Bool
    @State private var calendarEnabled: Bool
    @State private var note: String
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var reminderWarning = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    init(futureExpense: FutureExpense) {
        self.futureExpense = futureExpense
        _name = State(initialValue: futureExpense.name)
        _amountText = State(initialValue: "\(futureExpense.amount)")
        _expectedDate = State(initialValue: futureExpense.expectedDate)
        _selectedWalletID = State(initialValue: futureExpense.wallet?.id)
        _selectedMacroCategoryID = State(initialValue: futureExpense.macroCategory?.id)
        _selectedSubCategoryID = State(initialValue: futureExpense.subCategory?.id)
        _status = State(initialValue: futureExpense.status == .paid ? .paid : futureExpense.status)
        _notificationsEnabled = State(initialValue: futureExpense.notificationsEnabled)
        _calendarEnabled = State(initialValue: futureExpense.calendarEnabled)
        _note = State(initialValue: futureExpense.note ?? "")
    }

    private var isPaid: Bool {
        futureExpense.status == .paid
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
            if isPaid {
                Section {
                    LabeledContent("Nome", value: futureExpense.name)
                    LabeledContent("Importo", value: MoneyFormatter.string(futureExpense.amount))
                    LabeledContent("Stato", value: "Collegata a movimento")
                }

                Section {
                    Text("Questa spesa futura ha già un movimento collegato. Modifica il movimento collegato o crea una nuova correzione.")
                        .foregroundStyle(.secondary)
                }
            } else {
                editableForm
            }
        }
        .pocketlyFormStyle()
        .interactiveDismissDisabled(isSaving)
        .alert("Dati salvati, promemoria da verificare", isPresented: $reminderWarning) {
            Button("OK") { dismiss() }
        } message: {
            Text("Verifica la data, le notifiche e l’accesso completo al Calendario nelle Impostazioni di iOS. Controlla gli eventi esistenti prima di riprovare da Modifica.")
        }
        .navigationTitle("Modifica spesa futura")
        .onChange(of: notificationsEnabled) { _, newValue in
            requestNotificationPermissionIfNeeded(newValue)
        }
        .onChange(of: calendarEnabled) { _, newValue in
            requestCalendarPermissionIfNeeded(newValue)
        }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button(isPaid ? "Chiudi" : "Annulla") {
                    dismiss()
                }
            }

            if !isPaid {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salva") {
                        Task {
                            await save()
                        }
                    }
                    .disabled(isSaving)
                }
            }
        }
        .onAppear(perform: normalizeSelections)
    }

    private var editableForm: some View {
        Group {
            Section {
                TextField("Nome", text: $name)

                PocketlyMoneyField(title: "Importo previsto", text: $amountText)

                DatePicker("Data prevista", selection: $expectedDate, displayedComponents: .date)
            }

            Section {
                Picker("Stato", selection: $status) {
                    Text("Pianificata").tag(FutureExpenseStatus.planned)
                    Text("Annullata").tag(FutureExpenseStatus.cancelled)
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
                TextField("Nota", text: $note, axis: .vertical)
                    .lineLimit(2...4)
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

        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        futureExpense.name = trimmedName
        futureExpense.amount = amount
        futureExpense.expectedDate = expectedDate
        futureExpense.wallet = selectedWallet
        futureExpense.macroCategory = selectedMacroCategory
        futureExpense.subCategory = selectedSubCategory
        futureExpense.status = status
        futureExpense.notificationsEnabled = notificationsEnabled && status == .planned
        futureExpense.calendarEnabled = calendarEnabled && status == .planned
        futureExpense.note = trimmedNote.isEmpty ? nil : trimmedNote
        futureExpense.updatedAt = .now

        do {
            let synced = try await ReminderCommit.save(futureExpense, context: modelContext, calendar: calendarService,
                title: futureExpense.name, date: futureExpense.expectedDate,
                schedule: { await notificationService.scheduleFutureExpense(futureExpense) },
                cancel: { notificationService.cancelFutureExpense(id: futureExpense.id) })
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
