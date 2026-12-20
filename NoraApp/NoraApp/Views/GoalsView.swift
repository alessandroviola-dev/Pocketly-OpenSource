import SwiftData
import SwiftUI

struct GoalsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Goal.createdAt, order: .reverse) private var goals: [Goal]
    @State private var showingNewGoal = false
    @State private var editingGoal: Goal?
    @State private var goalToDelete: Goal?
    @State private var deletionFailed = false
    @State private var calendarWarning = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    var body: some View {
        let active = goals.filter { $0.status == .active }
        let saved = active.reduce(Decimal.zero) { $0 + $1.savedAmount }
        let target = active.reduce(Decimal.zero) { $0 + $1.targetAmount }
        return List {
            if !active.isEmpty {
                PocketlySummary(symbol: "target", title: "Accantonato per gli obiettivi attivi",
                                amount: saved, detail: "Traguardo complessivo: \(MoneyFormatter.string(target))")
            }
            if goals.isEmpty {
                ContentUnavailableView(
                    "Nessun obiettivo",
                    systemImage: "target",
                    description: Text("Aggiungi un obiettivo personale.")
                )
            } else {
                ForEach(goals) { goal in
                    goalRow(goal)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            editingGoal = goal
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                goalToDelete = goal
                            } label: {
                                Label("Elimina", systemImage: "trash")
                            }

                            Button {
                                editingGoal = goal
                            } label: {
                                Label("Modifica", systemImage: "pencil")
                            }
                            .tint(PocketlyUI.controlTint)
                        }
                }
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Obiettivi")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingNewGoal = true
                } label: {
                    Label("Aggiungi", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $showingNewGoal) {
            NavigationStack {
                NewGoalView()
            }
        }
        .sheet(item: $editingGoal) { goal in
            NavigationStack {
                EditGoalView(goal: goal)
            }
        }
        .alert("Verifica l’evento in Calendario", isPresented: $calendarWarning) {
            Button("OK", role: .cancel) {}
        }
        .alert("Eliminazione non riuscita", isPresented: $deletionFailed) {
            Button("OK", role: .cancel) { }
        } message: { Text("L’obiettivo non è stato eliminato. Riprova.") }
        .alert("Eliminare obiettivo?", isPresented: deleteConfirmationBinding) {
            Button("Annulla", role: .cancel) {
                goalToDelete = nil
            }
            Button("Elimina", role: .destructive) {
                deleteSelectedGoal()
            }
        } message: {
            Text("Questa azione aggiorna il budget ma non modifica i saldi wallet.")
        }
    }

    private func goalRow(_ goal: Goal) -> some View {
        HStack(spacing: 12) {
            PocketlyRowIcon(systemName: "target", tint: PocketlyUI.accent)

            VStack(alignment: .leading, spacing: 8) {
                Text(goal.name)
                    .font(.subheadline.weight(.semibold))

                Text("\(MoneyFormatter.string(goal.savedAmount)) accantonati su \(MoneyFormatter.string(goal.targetAmount))")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(PocketlyUI.secondaryText)

                let percent = GoalAllocationService.progress(savedAmount: goal.savedAmount, targetAmount: goal.targetAmount)
                ProgressView(value: NSDecimalNumber(decimal: percent).doubleValue, total: 100)
                    .tint(PocketlyUI.accent).accessibilityLabel("Avanzamento")
                HStack {
                    Text("Priorità: \(priorityTitle(goal.priority).lowercased())")
                    switch goal.status {
                    case .active: Text("Attivo")
                    case .paused: Text("In pausa")
                    case .archived: Text("Archiviato")
                    case .completed: Text("Completato")
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(PocketlyUI.secondaryText)
            }

            Spacer()

            Text(progressPercent(for: goal))
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .pocketlyListRowCard()
    }

    private func progressPercent(for goal: Goal) -> String {
        guard goal.targetAmount > .zero else { return "0%" }
        let ratio = min(max(goal.savedAmount / goal.targetAmount, .zero), Decimal(1))
        let percent = BudgetCalculator.roundedMoney(ratio * Decimal(100))
        return "\(decimalString(percent))%"
    }

    private func decimalString(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    private func priorityTitle(_ priority: GoalPriority) -> String {
        switch priority {
        case .low:
            "Bassa"
        case .medium:
            "Media"
        case .high:
            "Alta"
        }
    }

    private var deleteConfirmationBinding: Binding<Bool> {
        Binding(
            get: { goalToDelete != nil },
            set: { isPresented in
                if !isPresented {
                    goalToDelete = nil
                }
            }
        )
    }

    private func deleteSelectedGoal() {
        guard let goal = goalToDelete else {
            return
        }

        let id = goal.id
        let event = goal.calendarEventIdentifier
        goalToDelete = nil
        modelContext.delete(goal)
        do {
            try modelContext.save()
            notificationService.cancelGoal(id: id)
            if let event { calendarWarning = !calendarService.removeSavedEvent(event, repeating: false) }
        } catch {
            modelContext.rollback()
            deletionFailed = true
        }
    }
}
