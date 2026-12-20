//
//  GoalAllocationView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct GoalAllocationView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let snapshot: MonthlySnapshot

    @State private var drafts: [GoalAllocationDraft]
    @State private var errorMessage: String?
    @State private var showingConfirmAlert = false

    private var availableSavings: Decimal {
        GoalAllocationService.availableSavings(from: snapshot)
    }

    private var totalAssigned: Decimal {
        BudgetCalculator.roundedMoney(
            drafts.reduce(Decimal.zero) { total, draft in
                total + DecimalInputParser.decimal(from: draft.amountText)
            }
        )
    }

    init(snapshot: MonthlySnapshot, goals: [Goal]) {
        self.snapshot = snapshot

        let proposals = GoalAllocationService.proposals(for: snapshot, goals: goals)
        _drafts = State(initialValue: proposals.map { proposal in
            GoalAllocationDraft(
                goal: proposal.goal,
                remainingAmount: proposal.remainingAmount,
                monthlyContribution: proposal.monthlyContribution,
                proposedAmount: proposal.proposedAmount,
                amountText: "\(proposal.proposedAmount)"
            )
        })
    }

    var body: some View {
        Form {
            Section("Mese chiuso") {
                LabeledContent("Periodo", value: "\(monthName(snapshot.month)) \(String(snapshot.year))")
                LabeledContent("Risparmio disponibile", value: MoneyFormatter.string(availableSavings))
                LabeledContent("Totale da assegnare", value: MoneyFormatter.string(totalAssigned))
            }

            if snapshot.goalsAllocated {
                Section {
                    ContentUnavailableView(
                        "Obiettivi già aggiornati",
                        systemImage: "checkmark.circle",
                        description: Text("Le quote obiettivo di questo mese sono già state applicate.")
                    )
                }
            } else if availableSavings <= .zero {
                Section {
                    ContentUnavailableView(
                        "Nessun risparmio disponibile",
                        systemImage: "tray",
                        description: Text("Questo mese non c'è risparmio disponibile da assegnare.")
                    )
                }
            } else if drafts.isEmpty {
                Section {
                    ContentUnavailableView(
                        "Nessun obiettivo attivo",
                        systemImage: "target",
                        description: Text("Non ci sono obiettivi active con importo residuo.")
                    )
                }
            } else {
                Section("Obiettivi active") {
                    ForEach($drafts) { $draft in
                        goalAllocationRow($draft)
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(PocketlyUI.expenseRed)
                    }
                }
            }
        }
        .pocketlyFormStyle()
        .navigationTitle("Assegna risparmio")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Annulla") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .primaryAction) {
                Button("Salta") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Conferma") {
                    requestConfirmation()
                }
                .disabled(!canConfirm)
            }
        }
        .alert("Confermare assegnazioni?", isPresented: $showingConfirmAlert) {
            Button("Annulla", role: .cancel) { }
            Button("Aggiorna obiettivi") {
                confirmAllocations()
            }
        } message: {
            Text("Pocketly aggiornerà solo gli importi accantonati negli obiettivi. Wallet, movimenti e risparmio storico non verranno modificati.")
        }
    }

    private var canConfirm: Bool {
        snapshot.isClosed
            && !snapshot.goalsAllocated
            && availableSavings > .zero
            && !drafts.isEmpty
    }

    private func goalAllocationRow(_ draft: Binding<GoalAllocationDraft>) -> some View {
        let currentSaved = draft.wrappedValue.goal.savedAmount
        let targetAmount = draft.wrappedValue.goal.targetAmount
        let inputAmount = DecimalInputParser.decimal(from: draft.wrappedValue.amountText)
        let estimatedSaved = min(BudgetCalculator.roundedMoney(currentSaved + inputAmount), targetAmount)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                PocketlyRowIcon(systemName: "target", tint: tint(for: draft.wrappedValue.goal.priority))

                VStack(alignment: .leading, spacing: 4) {
                    Text(draft.wrappedValue.goal.name)
                        .font(.headline)

                    Text("Target \(MoneyFormatter.string(targetAmount))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            VStack(alignment: .leading, spacing: 6) {
                detailLine("Accantonato", amount: currentSaved)
                detailLine("Residuo", amount: draft.wrappedValue.remainingAmount)
                detailLine("Quota proposta", amount: draft.wrappedValue.proposedAmount)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Importo da assegnare")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                TextField("0,00", text: draft.amountText)
                    .font(.title2.weight(.semibold)).monospacedDigit()
                .keyboardType(.decimalPad)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Progresso \(percent(currentSaved, targetAmount: targetAmount)) → \(percent(estimatedSaved, targetAmount: targetAmount))")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                ProgressView(
                    value: NSDecimalNumber(decimal: estimatedSaved).doubleValue,
                    total: max(NSDecimalNumber(decimal: targetAmount).doubleValue, 1)
                )
                .tint(tint(for: draft.wrappedValue.goal.priority))
            }
        }
        .padding(.vertical, 8)
    }

    private func detailLine(_ title: String, amount: Decimal) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(MoneyFormatter.string(amount))
                .fontWeight(.semibold)
        }
        .font(.caption)
    }

    private func requestConfirmation() {
        if let message = GoalAllocationService.validationMessage(drafts: drafts, snapshot: snapshot) {
            errorMessage = message
            return
        }

        errorMessage = nil
        showingConfirmAlert = true
    }

    private func confirmAllocations() {
        do {
            try GoalAllocationService.apply(drafts: drafts, to: snapshot, in: modelContext)
            dismiss()
        } catch {
            errorMessage = "Non è stato possibile aggiornare gli obiettivi."
        }
    }

    private func percent(_ savedAmount: Decimal, targetAmount: Decimal) -> String {
        "\(decimalString(GoalAllocationService.progress(savedAmount: savedAmount, targetAmount: targetAmount)))%"
    }

    private func decimalString(_ value: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 2
        return formatter.string(from: value as NSDecimalNumber) ?? "\(value)"
    }

    private func tint(for priority: GoalPriority) -> Color {
        switch priority {
        case .high:
            return PocketlyUI.expenseRed
        case .medium:
            return PocketlyUI.accent
        case .low:
            return PocketlyUI.incomeGreen
        }
    }

    private func monthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        return formatter.monthSymbols[max(0, min(month - 1, 11))].capitalized
    }
}
