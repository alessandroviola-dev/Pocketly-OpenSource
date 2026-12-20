//
//  SavingsHistoryView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import SwiftData
import SwiftUI

struct SavingsHistoryView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \Goal.createdAt) private var goals: [Goal]
    @Query(sort: \MonthlySnapshot.createdAt, order: .reverse) private var snapshots: [MonthlySnapshot]

    @State private var selectedYear = Calendar.current.component(.year, from: Date())
    @State private var allocationSnapshot: MonthlySnapshot?

    private let service = MonthlySnapshotService()

    private var summary: AnnualSavingsSummary {
        service.annualSummary(
            year: selectedYear,
            snapshots: snapshots,
            wallets: wallets,
            transactions: transactions
        )
    }

    private var availableYears: [Int] {
        Set(service.availableYears(from: snapshots) + transactions.map { Calendar.current.component(.year, from: $0.date) }).sorted(by: >)
    }

    private var currentMonth: MonthlySavingsMonth? {
        summary.months.first { $0.isCurrentMonth }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                currentMonthSection
                annualSummarySection
                monthHistorySection

            }
            .padding(18)
        }
        .pocketlyScreenBackground()
        .navigationTitle("Risparmio")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    ForEach(availableYears, id: \.self) { year in
                        Button(String(year)) {
                            selectedYear = year
                        }
                    }
                } label: {
                    Label {
                        Text(String(selectedYear))
                    } icon: {
                        Image(systemName: "calendar")
                    }
                }
            }
        }
        .sheet(item: $allocationSnapshot) { snapshot in
            NavigationStack {
                GoalAllocationView(snapshot: snapshot, goals: goals)
            }
        }
    }

    private var currentMonthSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader("Mese corrente", systemImage: "chart.line.uptrend.xyaxis")

            if let currentMonth {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .lastTextBaseline) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Risparmio")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)

                            Text(money(currentMonth.savedAmount))
                                .font(.largeTitle.bold()).monospacedDigit()
                                .foregroundStyle(amountColor(currentMonth.savedAmount))
                                .lineLimit(1)
                                .minimumScaleFactor(0.55)
                        }

                        Spacer()

                        statusPill(currentMonth.isClosed ? "Chiuso" : "In corso")
                    }

                    VStack(spacing: 10) {
                        balanceLine("Saldo iniziale", amount: currentMonth.openingTotalBalance)
                        balanceLine(
                            currentMonth.isClosed ? "Saldo finale" : "Saldo corrente",
                            amount: currentMonth.closingOrCurrentBalance
                        )
                    }

                    if currentMonth.isClosed {
                        Text("Questo mese è chiuso. Le modifiche successive ai saldi non ricalcolano lo snapshot.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)

                        allocationAction(for: currentMonth)
                    } else {
                        Text("Il mese si chiude automaticamente al cambio di mese, usando i movimenti registrati.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                ContentUnavailableView(
                    "Snapshot non disponibile",
                    systemImage: "tray",
                    description: Text("Qui vedi il riepilogo quando il mese selezionato ha dati disponibili.")
                )
                .frame(maxWidth: .infinity, minHeight: 180)
            }
        }
        .padding(18)
        .pocketlyGlassCard(highlighted: true)
    }

    private var annualSummarySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Riepilogo " + String(selectedYear), systemImage: "calendar")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                metricCard("Totale anno", value: MoneyFormatter.string(summary.totalSaved), tint: amountColor(summary.totalSaved))
                metricCard("Media mensile", value: MoneyFormatter.string(summary.monthlyAverage), tint: amountColor(summary.monthlyAverage))
                metricCard("Miglior mese", value: monthMetric(summary.bestMonth), tint: PocketlyUI.incomeGreen)
                metricCard("Peggior mese", value: monthMetric(summary.worstMonth), tint: PocketlyUI.expenseRed)
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private var monthHistorySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Storico mesi", systemImage: "list.bullet.rectangle")

            VStack(spacing: 0) {
                ForEach(summary.months) { month in
                    monthRow(month)

                    if month.id != summary.months.last?.id {
                        Divider()
                            .padding(.leading, 42)
                    }
                }
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private func monthRow(_ month: MonthlySavingsMonth) -> some View {
        HStack(alignment: .top, spacing: 12) {
            PocketlyRowIcon(systemName: month.isClosed ? "checkmark.circle" : "calendar", tint: monthTint(month))

            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Text(monthName(month.month))
                        .font(.subheadline.weight(.semibold))

                    Spacer()

                    Text(money(month.savedAmount))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(amountColor(month.savedAmount))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }

                Text(monthStatus(month))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Inizio: \(money(month.openingTotalBalance))")
                    Text("\(month.isClosed ? "Fine" : month.isCurrentMonth ? "Corrente" : "Fine"): \(money(month.closingOrCurrentBalance))")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 11)
    }

    private func metricCard(_ title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tint)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
        .padding(12)
        .background(PocketlyUI.innerFill)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 9) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(PocketlyUI.accent)

            Text(title)
                .font(.headline.weight(.semibold))
        }
    }

    private func balanceLine(_ title: String, amount: Decimal?) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)

            Spacer()

            Text(money(amount))
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
        }
        .font(.subheadline)
    }

    private func statusPill(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(PocketlyUI.innerFill)
            .clipShape(Capsule())
    }

    @ViewBuilder
    private func allocationAction(for month: MonthlySavingsMonth) -> some View {
        if let snapshot = month.snapshot, snapshot.goalsAllocated {
            HStack(spacing: 8) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(PocketlyUI.incomeGreen)

                Text("Obiettivi aggiornati per questo mese.")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        } else if (month.savedAmount ?? .zero) <= .zero {
            Text("Questo mese non c'è risparmio disponibile da assegnare.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else if let snapshot = month.snapshot {
            Button("Assegna agli obiettivi") {
                allocationSnapshot = snapshot
            }
            .buttonStyle(PocketlyPrimaryButtonStyle())
        }
    }

    private func money(_ amount: Decimal?) -> String {
        guard let amount else {
            return "-"
        }

        return MoneyFormatter.string(amount)
    }

    private func amountColor(_ amount: Decimal?) -> Color {
        guard let amount else {
            return .secondary
        }

        return amount < .zero ? PocketlyUI.expenseRed : PocketlyUI.incomeGreen
    }

    private func monthTint(_ month: MonthlySavingsMonth) -> Color {
        if month.isClosed {
            return PocketlyUI.incomeGreen
        }

        return month.isCurrentMonth ? PocketlyUI.accent : PocketlyUI.secondaryText
    }

    private func monthStatus(_ month: MonthlySavingsMonth) -> String {
        if month.isClosed {
            return "Chiuso"
        }

        if month.isCurrentMonth, month.snapshot != nil {
            return "In corso"
        }

        return "Nessuno snapshot"
    }

    private func monthMetric(_ month: MonthlySavingsMonth?) -> String {
        guard let month, let savedAmount = month.savedAmount else {
            return "Nessun dato"
        }

        return "\(monthName(month.month)) · \(MoneyFormatter.string(savedAmount))"
    }

    private func monthName(_ month: Int) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "it_IT")
        return formatter.monthSymbols[max(0, min(month - 1, 11))].capitalized
    }
}
