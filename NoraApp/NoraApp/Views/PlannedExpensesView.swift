//
//  PlannedExpensesView.swift
//  NoraApp
//
//  Created by Codex on 16/05/26.
//

import SwiftUI
import SwiftData

struct PlannedExpensesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \FixedExpense.createdAt, order: .reverse) private var fixedExpenses: [FixedExpense]
    @Query(sort: \FutureExpense.expectedDate) private var futureExpenses: [FutureExpense]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]

    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]
    @State private var isAddingFixedExpense = false
    @State private var isAddingFutureExpense = false
    @State private var fixedExpenseToEdit: FixedExpense?
    @State private var futureExpenseToEdit: FutureExpense?
    @State private var fixedExpenseToDelete: FixedExpense?
    @State private var futureExpenseToDelete: FutureExpense?
    @State private var blockedDeletionMessage: String?

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    var body: some View {
        let active = fixedExpenses.filter { $0.status == .active }
        let planned = futureExpenses.filter { $0.status == .planned }
        return List {
            if !active.isEmpty || !planned.isEmpty {
                PocketlySummary(symbol: "repeat", title: "Spese fisse mensili",
                                amount: active.reduce(Decimal.zero) { $0 + $1.amount },
                                detail: "Fisse attive: \(active.count) · Spese future pianificate: \(planned.count)")
            }
            ForEach(active) { rule in
                let gaps = RecurringSchedule.gaps(rule, transactions: transactions, firstUse: settings.first?.createdAt, now: .now)
                if !gaps.isEmpty {
                    DisclosureGroup("\(rule.name) · mesi da verificare: \(gaps.count)") {
                        Text("Nessun addebito automatico per questi mesi. La regola potrebbe essere stata sospesa o modificata. Controlla i movimenti e registra manualmente solo pagamenti mancanti. I movimenti manuali non sono collegati alla regola.")
                            .font(.footnote)
                        ForEach(gaps, id: \.self) { date in
                            Text(date, format: .dateTime.month(.wide).year())
                        }
                    }
                }
            }
            Section("Spese fisse") {
                if fixedExpenses.isEmpty {
                    emptyRow("Nessuna spesa fissa")
                } else {
                    ForEach(fixedExpenses) { fixedExpense in
                        fixedExpenseRow(fixedExpense)
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    fixedExpenseToDelete = fixedExpense
                                } label: {
                                    Label("Elimina", systemImage: "trash")
                                }

                                Button {
                                    fixedExpenseToEdit = fixedExpense
                                } label: {
                                    Label("Modifica", systemImage: "pencil")
                                }
                                .tint(PocketlyUI.controlTint)
                            }
                    }
                }
            }

            Section("Spese future") {
                if futureExpenses.isEmpty {
                    emptyRow("Nessuna spesa futura")
                } else {
                    ForEach(futureExpenses) { futureExpense in
                        futureExpenseRow(futureExpense)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                futureExpenseToEdit = futureExpense
                            }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) {
                                    requestDelete(futureExpense)
                                } label: {
                                    Label("Elimina", systemImage: "trash")
                                }

                                Button {
                                    futureExpenseToEdit = futureExpense
                                } label: {
                                    Label("Modifica", systemImage: "pencil")
                                }
                                .tint(PocketlyUI.controlTint)
                            }
                    }
                }
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Previste")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        isAddingFixedExpense = true
                    } label: {
                        Label("Spesa fissa", systemImage: "repeat")
                    }

                    Button {
                        isAddingFutureExpense = true
                    } label: {
                        Label("Spesa futura", systemImage: "calendar")
                    }
                } label: {
                    Label("Aggiungi", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isAddingFixedExpense) {
            NavigationStack {
                NewFixedExpenseView()
            }
        }
        .sheet(isPresented: $isAddingFutureExpense) {
            NavigationStack {
                NewFutureExpenseView()
            }
        }
        .sheet(item: $fixedExpenseToEdit) { fixedExpense in
            NavigationStack {
                EditFixedExpenseView(fixedExpense: fixedExpense)
            }
        }
        .sheet(item: $futureExpenseToEdit) { futureExpense in
            NavigationStack {
                EditFutureExpenseView(futureExpense: futureExpense)
            }
        }
        .alert("Eliminare spesa fissa?", isPresented: fixedDeleteConfirmationBinding) {
            Button("Annulla", role: .cancel) {
                fixedExpenseToDelete = nil
            }
            Button("Elimina", role: .destructive) {
                deleteSelectedFixedExpense()
            }
        } message: {
            Text("Le spese con movimenti collegati non possono essere cancellate. Puoi archiviarle per fermare i prossimi addebiti.")
        }
        .alert("Eliminare spesa futura?", isPresented: futureDeleteConfirmationBinding) {
            Button("Annulla", role: .cancel) {
                futureExpenseToDelete = nil
            }
            Button("Elimina", role: .destructive) {
                deleteSelectedFutureExpense()
            }
        } message: {
            Text("Le spese già contabilizzate vengono conservate nello storico.")
        }
        .alert("Azione non disponibile", isPresented: blockedDeletionBinding) {
            Button("OK", role: .cancel) {
                blockedDeletionMessage = nil
            }
        } message: {
            Text(blockedDeletionMessage ?? "")
        }
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .foregroundStyle(PocketlyUI.secondaryText)
            .pocketlyListRowCard()
    }

    private func fixedExpenseRow(_ fixedExpense: FixedExpense) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Button {
                fixedExpenseToEdit = fixedExpense
            } label: {
                HStack(spacing: 12) {
                    PocketlyRowIcon(systemName: "arrow.triangle.2.circlepath", tint: PocketlyUI.accent)

                    VStack(alignment: .leading, spacing: 6) {
                        Text(fixedExpense.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(PocketlyUI.primaryText)

                        Text(fixedExpenseDetails(fixedExpense))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(PocketlyUI.secondaryText)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        Text(MoneyFormatter.string(fixedExpense.amount))
                            .fontWeight(.semibold)
                            .foregroundStyle(PocketlyUI.primaryText)

                        statusBadge(fixedExpenseStatusTitle(fixedExpense.status), isActive: fixedExpense.status == .active)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .pocketlyListRowCard()
    }

    private func futureExpenseRow(_ futureExpense: FutureExpense) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                PocketlyRowIcon(systemName: "calendar", tint: PocketlyUI.accent)

                VStack(alignment: .leading, spacing: 4) {
                    Text(futureExpense.name)
                        .font(.subheadline.weight(.semibold))

                    Text(futureExpenseDetails(futureExpense))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(PocketlyUI.secondaryText)
                }

                Spacer()

                Text(MoneyFormatter.string(futureExpense.amount))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

        }
        .pocketlyListRowCard()
    }

    private func fixedExpenseDetails(_ fixedExpense: FixedExpense) -> String {
        var details = ["Mensile"]

        if let day = fixedExpense.expectedDayOfMonth {
            details.append("giorno \(day)")
        }

        if let walletName = fixedExpense.wallet?.name {
            details.append(walletName)
        }

        if let categoryName = fixedExpense.macroCategory?.name {
            details.append(categoryName)
        }

        if let subCategoryName = fixedExpense.subCategory?.name {
            details.append(subCategoryName)
        }

        return details.joined(separator: " · ")
    }

    private func fixedExpenseStatusTitle(_ status: FixedExpenseStatus) -> String {
        switch status {
        case .active:
            return "Attiva"
        case .paused:
            return "In pausa"
        case .archived:
            return "Archiviata"
        }
    }

    private func statusBadge(_ text: String, isActive: Bool) -> some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(isActive ? PocketlyUI.accent : PocketlyUI.secondaryText)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((isActive ? PocketlyUI.accent : PocketlyUI.secondaryText).opacity(0.12))
            .clipShape(Capsule())
    }

    private func futureExpenseDetails(_ futureExpense: FutureExpense) -> String {
        var details = [
            futureExpense.expectedDate.formatted(date: .abbreviated, time: .omitted),
            futureExpenseStatusTitle(futureExpense.status)
        ]

        if let walletName = futureExpense.wallet?.name {
            details.append(walletName)
        }

        if let categoryName = futureExpense.macroCategory?.name {
            details.append(categoryName)
        }

        if let subCategoryName = futureExpense.subCategory?.name {
            details.append(subCategoryName)
        }

        return details.joined(separator: " · ")
    }

    private func futureExpenseStatusTitle(_ status: FutureExpenseStatus) -> String {
        switch status {
        case .planned:
            return "Pianificata"
        case .paid:
            return "Collegata a movimento"
        case .cancelled:
            return "Annullata"
        }
    }

    private var fixedDeleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { fixedExpenseToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    fixedExpenseToDelete = nil
                }
            }
        )
    }

    private var futureDeleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { futureExpenseToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    futureExpenseToDelete = nil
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

    private func requestDelete(_ futureExpense: FutureExpense) {
        futureExpenseToDelete = futureExpense
    }

    private func deleteSelectedFixedExpense() {
        guard let fixedExpense = fixedExpenseToDelete else {
            return
        }

        fixedExpenseToDelete = nil
        guard !transactions.contains(where: { $0.linkedFixedExpense?.id == fixedExpense.id }) else {
            blockedDeletionMessage = "Archivia la spesa per conservare i movimenti collegati."
            return
        }
        let id = fixedExpense.id
        let event = fixedExpense.calendarEventIdentifier
        modelContext.delete(fixedExpense)
        guard commitDeletion() else { return }
        notificationService.cancelFixedExpense(id: id)
        if let event, !calendarService.removeSavedEvent(event, repeating: true) {
            blockedDeletionMessage = "Spesa eliminata. Controlla la serie di eventi in Calendario."
        }
    }

    private func deleteSelectedFutureExpense() {
        guard let futureExpense = futureExpenseToDelete else {
            return
        }

        futureExpenseToDelete = nil
        guard futureExpense.status != .paid, futureExpense.paidTransaction == nil,
              !transactions.contains(where: { $0.linkedFutureExpense?.id == futureExpense.id }) else {
            blockedDeletionMessage = "La spesa è già stata contabilizzata."
            return
        }
        let id = futureExpense.id
        let event = futureExpense.calendarEventIdentifier
        modelContext.delete(futureExpense)
        guard commitDeletion() else { return }
        notificationService.cancelFutureExpense(id: id)
        if let event, !calendarService.removeSavedEvent(event, repeating: false) {
            blockedDeletionMessage = "Spesa eliminata. Controlla l’evento in Calendario."
        }
    }

    private func commitDeletion() -> Bool {
        do {
            try modelContext.save()
            return true
        } catch {
            modelContext.rollback()
            blockedDeletionMessage = "Non è stato possibile eliminare la spesa. Riprova."
            return false
        }
    }
}
