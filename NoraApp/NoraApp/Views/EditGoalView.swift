//
//  EditGoalView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct EditGoalView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let goal: Goal

    @State private var name: String
    @State private var targetAmountText: String
    @State private var savedAmountText: String
    @State private var hasTargetDate: Bool
    @State private var targetDate: Date
    @State private var priority: GoalPriority
    @State private var status: GoalStatus
    @State private var manualContributionText: String
    @State private var notificationsEnabled: Bool
    @State private var calendarEnabled: Bool
    @State private var errorMessage: String?
    @State private var isSaving = false
    @State private var reminderWarning = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    init(goal: Goal) {
        self.goal = goal
        _name = State(initialValue: goal.name)
        _targetAmountText = State(initialValue: "\(goal.targetAmount)")
        _savedAmountText = State(initialValue: "\(goal.savedAmount)")
        _hasTargetDate = State(initialValue: goal.targetDate != nil)
        _targetDate = State(initialValue: goal.targetDate ?? Date())
        _priority = State(initialValue: goal.priority)
        _status = State(initialValue: goal.status)
        _manualContributionText = State(initialValue: goal.manualMonthlyContribution.map { "\($0)" } ?? "")
        _notificationsEnabled = State(initialValue: goal.notificationsEnabled)
        _calendarEnabled = State(initialValue: goal.calendarEnabled)
    }

    var body: some View {
        Form {
            Section("Obiettivo") {
                TextField("Nome", text: $name)
                amountField("Importo target", text: $targetAmountText)
                amountField("Già accantonato", text: $savedAmountText)
            }

            Section("Pianificazione") {
                Toggle("Data finale", isOn: $hasTargetDate)
                if hasTargetDate {
                    DatePicker("Data", selection: $targetDate, displayedComponents: .date)
                }

                Picker("Priorità", selection: $priority) {
                    Text("Bassa").tag(GoalPriority.low)
                    Text("Media").tag(GoalPriority.medium)
                    Text("Alta").tag(GoalPriority.high)
                }
                .pickerStyle(.segmented)

                Picker("Stato", selection: $status) {
                    Text("Attivo").tag(GoalStatus.active)
                    Text("In pausa").tag(GoalStatus.paused)
                    Text("Completato").tag(GoalStatus.completed)
                    Text("Archiviato").tag(GoalStatus.archived)
                }

                amountField("Contributo mensile opzionale", text: $manualContributionText)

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
        .navigationTitle("Modifica obiettivo")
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
    }

    private func amountField(_ title: String, text: Binding<String>) -> some View {
        PocketlyMoneyField(title: title, text: text)
    }

    private func save() async {
        errorMessage = nil
        isSaving = true
        defer { isSaving = false }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else {
            errorMessage = "Inserisci un nome."
            return
        }

        let targetAmount = DecimalInputParser.decimal(from: targetAmountText)
        guard targetAmount > .zero else {
            errorMessage = "Inserisci un importo target valido."
            return
        }

        guard let savedAmount = DecimalInputParser.validatedAmount(from: savedAmountText, emptyIsZero: true),
              savedAmount >= .zero else {
            errorMessage = "Inserisci un importo accantonato valido e non negativo."
            return
        }

        guard savedAmount <= targetAmount else {
            errorMessage = "L'importo accantonato non può superare il target."
            return
        }

        guard let manualContribution = DecimalInputParser.validatedAmount(from: manualContributionText, emptyIsZero: true),
              manualContribution >= .zero else {
            errorMessage = "Inserisci un contributo mensile valido e non negativo."
            return
        }

        guard !(notificationsEnabled && status == .active) || hasTargetDate else {
            errorMessage = "Per attivare le notifiche inserisci una data finale."
            return
        }

        guard !(calendarEnabled && status == .active) || hasTargetDate else {
            errorMessage = "Per aggiungere l'obiettivo al Calendario inserisci una data finale."
            return
        }

        goal.name = trimmedName
        goal.targetAmount = targetAmount
        goal.savedAmount = savedAmount
        goal.targetDate = hasTargetDate ? targetDate : nil
        goal.priority = priority
        goal.status = status
        goal.manualMonthlyContribution = manualContributionText.isEmpty ? nil : manualContribution
        goal.notificationsEnabled = notificationsEnabled && status == .active
        goal.calendarEnabled = calendarEnabled && status == .active
        goal.updatedAt = .now

        do {
            let synced = try await ReminderCommit.save(goal, context: modelContext, calendar: calendarService,
                title: "Obiettivo: \(goal.name)", date: goal.targetDate,
                schedule: { await notificationService.scheduleGoal(goal) },
                cancel: { notificationService.cancelGoal(id: goal.id) })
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
}
