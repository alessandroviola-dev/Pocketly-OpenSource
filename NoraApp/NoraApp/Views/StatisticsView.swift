//
//  StatisticsView.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import Charts
import SwiftData
import SwiftUI

struct StatisticsView: View {
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]

    @State private var selectedYear = Calendar.current.component(.year, from: Date())
    @State private var selectedMonth = Calendar.current.component(.month, from: Date())
    @State private var selectedCategoryName: String?

    private var bookedTransactions: [Transaction] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return transactions.filter { calendar.startOfDay(for: $0.date) <= today }
    }

    private var summary: MonthlySpendingSummary {
        SpendingAnalyticsService.monthlySummary(
            year: selectedYear,
            month: selectedMonth,
            transactions: bookedTransactions
        )
    }

    private var availableYears: [Int] {
        let transactionYears = transactions
            .filter { $0.type == .expense }
            .map { Calendar.current.component(.year, from: $0.date) }
        return Array(Set(transactionYears + [Calendar.current.component(.year, from: Date())]))
            .sorted(by: >)
    }

    private var categoryNames: [String] {
        SpendingAnalyticsService.availableCategoryNames(
            year: selectedYear,
            transactions: bookedTransactions
        )
    }

    private var activeCategoryName: String? {
        if let selectedCategoryName, categoryNames.contains(selectedCategoryName) {
            return selectedCategoryName
        }

        return summary.topCategory?.name ?? categoryNames.first
    }

    private var annualTrend: [MonthlyCategoryTrend] {
        guard let activeCategoryName else {
            return []
        }

        return SpendingAnalyticsService.annualTrend(
            year: selectedYear,
            categoryName: activeCategoryName,
            transactions: bookedTransactions,
            firstUseDate: settings.first?.createdAt
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                headerSection
                monthSummarySection
                categoryChartSection
                categoryRankingSection
                annualTrendSection
            }
            .padding(18)
        }
        .pocketlyScreenBackground()
        .navigationTitle("Statistiche")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: syncSelectedCategory)
        .onChange(of: selectedYear) { _, _ in syncSelectedCategory() }
        .onChange(of: selectedMonth) { _, _ in syncSelectedCategory() }
        .onChange(of: transactions.count) { _, _ in syncSelectedCategory() }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(MoneyFormatter.string(summary.total))
                        .font(.largeTitle.bold()).monospacedDigit()

                    Text("Spese contabilizzate nel mese")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }

            HStack(spacing: 8) {
                Picker("Mese", selection: $selectedMonth) {
                    ForEach(1...12, id: \.self) { month in
                        Text(SpendingAnalyticsService.monthName(month)).tag(month)
                    }
                }
                .labelsHidden()

                Picker("Anno", selection: $selectedYear) {
                    ForEach(availableYears, id: \.self) { year in
                        Text(String(year)).tag(year)
                    }
                }
                .labelsHidden()
            }
            .pickerStyle(.menu)
        }
        .padding(18)
        .pocketlyGlassCard(highlighted: true)
    }

    private var monthSummarySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Riepilogo mese", systemImage: "calendar")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                metricCard("Movimenti in uscita", value: String(summary.topTransactions.count), tint: PocketlyUI.primaryText)
                metricCard("Categoria più alta", value: summary.topCategory?.name ?? "Nessun dato", tint: PocketlyUI.accent)
                metricCard("Variazione mese", value: variationText(summary), tint: variationColor(summary.totalDifference))
                metricCard(
                    "Totale anno",
                    value: MoneyFormatter.string(
                        SpendingAnalyticsService.annualTotal(
                            year: selectedYear,
                            transactions: bookedTransactions
                        )
                    ),
                    tint: PocketlyUI.primaryText
                )
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private var categoryChartSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Spese per categoria", systemImage: "chart.bar.xaxis")

            if summary.categories.isEmpty {
                emptyState("Nessuna spesa nel mese", systemImage: "tray")
            } else {
                Chart(summary.categories) { category in
                    BarMark(
                        x: .value("Importo", doubleValue(category.amount)),
                        y: .value("Categoria", category.name)
                    )
                    .foregroundStyle(PocketlyUI.graph)
                    .cornerRadius(5)
                }
                .chartXAxis {
                    AxisMarks(position: .bottom)
                }
                .frame(height: max(180, CGFloat(summary.categories.count) * 34))
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private var categoryRankingSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("Classifica categorie", systemImage: "list.number")

            if summary.categories.isEmpty {
                emptyState("Nessuna categoria da mostrare", systemImage: "tag")
            } else {
                VStack(spacing: 0) {
                    ForEach(summary.categories) { category in
                        categoryRow(category)

                        if category.id != summary.categories.last?.id {
                            Divider()
                                .padding(.leading, 42)
                        }
                    }
                }
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private var annualTrendSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                sectionHeader("Andamento annuale", systemImage: "chart.line.uptrend.xyaxis")

                Spacer()

                if !categoryNames.isEmpty {
                    Picker("Categoria", selection: selectedCategoryBinding) {
                        ForEach(categoryNames, id: \.self) { name in
                            Text(name).tag(Optional(name))
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }
            }

            if let activeCategoryName {
                Text(activeCategoryName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Chart(annualTrend) { month in
                    BarMark(
                        x: .value("Mese", SpendingAnalyticsService.shortMonthName(month.month)),
                        y: .value("Importo", doubleValue(month.amount))
                    )
                    .foregroundStyle(PocketlyUI.graph)
                    .cornerRadius(4)
                }
                .frame(height: 190)

                VStack(spacing: 0) {
                    ForEach(annualTrend) { month in
                        HStack {
                            Text(SpendingAnalyticsService.monthName(month.month))
                            Spacer()
                            Text(MoneyFormatter.string(month.amount))
                                .fontWeight(.semibold)
                        }
                        .font(.subheadline)
                        .padding(.vertical, 8)

                        if month.month != annualTrend.last?.month {
                            Divider()
                        }
                    }
                }
            } else {
                emptyState("Nessun dato annuale", systemImage: "chart.bar")
            }
        }
        .padding(18)
        .pocketlyGlassCard(cornerRadius: 26)
    }

    private func categoryRow(_ category: CategorySpendingSummary) -> some View {
        HStack(spacing: 12) {
            PocketlyRowIcon(systemName: "tag", tint: PocketlyUI.accent)

            VStack(alignment: .leading, spacing: 4) {
                Text(category.name)
                    .font(.subheadline.weight(.semibold))

                Text("\(SpendingAnalyticsService.percentageString(category.percentage))% del mese")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(categoryVariationText(category))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(variationColor(category.difference))
            }

            Spacer()

            Text(MoneyFormatter.string(category.amount))
                .font(.subheadline.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 10)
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

    private func emptyState(_ title: String, systemImage: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.title3)
                .foregroundStyle(.secondary)

            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 150)
    }

    private var selectedCategoryBinding: Binding<String?> {
        Binding(
            get: { activeCategoryName },
            set: { selectedCategoryName = $0 }
        )
    }

    private func syncSelectedCategory() {
        guard !categoryNames.isEmpty else {
            selectedCategoryName = nil
            return
        }

        if let selectedCategoryName, categoryNames.contains(selectedCategoryName) {
            return
        }

        selectedCategoryName = summary.topCategory?.name ?? categoryNames.first
    }

    private func variationText(_ summary: MonthlySpendingSummary) -> String {
        if summary.isNewSpending {
            return "Nuova spesa"
        }

        guard let percentage = summary.totalPercentageChange else {
            return "Nessuna variazione"
        }

        return signedPercentage(percentage)
    }

    private func categoryVariationText(_ category: CategorySpendingSummary) -> String {
        if category.isNewSpending {
            return "Nuova spesa"
        }

        guard let percentageChange = category.percentageChange else {
            return "Nessuna variazione"
        }

        return "\(signedPercentage(percentageChange)) rispetto al mese precedente"
    }

    private func signedPercentage(_ value: Decimal) -> String {
        let prefix = value > .zero ? "+" : ""
        return "\(prefix)\(SpendingAnalyticsService.percentageString(value))%"
    }

    private func variationColor(_ value: Decimal) -> Color {
        if value > .zero {
            return PocketlyUI.expenseRed
        }

        if value < .zero {
            return PocketlyUI.incomeGreen
        }

        return PocketlyUI.secondaryText
    }

    private func doubleValue(_ amount: Decimal) -> Double {
        NSDecimalNumber(decimal: amount).doubleValue
    }
}
