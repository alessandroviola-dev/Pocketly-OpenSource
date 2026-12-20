import SwiftUI
import SwiftData

struct HomeView: View {
    enum Section: String { case home, movements, plans, goals }
    @State private var section: Section
    @Environment(\.scenePhase) private var phase
    @State private var showingQuickExpense = false
    private let isPreview: Bool

    init(isPreview: Bool = false, initialSection: Section = .home) {
        self.isPreview = isPreview
        _section = State(initialValue: initialSection)
    }

    var body: some View {
        TabView(selection: $section) {
            Tab("Home", systemImage: "house", value: Section.home) {
                NavigationStack { Dashboard(section: $section, isPreview: isPreview) }
            }
            Tab("Movimenti", systemImage: "list.bullet.rectangle", value: Section.movements) {
                NavigationStack { TransactionsView() }
            }
            Tab("Previste", systemImage: "calendar", value: Section.plans) {
                NavigationStack { PlannedExpensesView() }
            }
            Tab("Obiettivi", systemImage: "target", value: Section.goals) {
                NavigationStack { GoalsView() }
            }
        }
        .sheet(isPresented: $showingQuickExpense) {
            NavigationStack { NewTransactionView(quickExpense: true) }
        }
        .onChange(of: phase == .active && ExpenseShortcut.shared.pending, initial: true) { _, ready in
            guard ready, !isPreview else { return }
            ExpenseShortcut.shared.pending = false
            showingQuickExpense = true
        }
        .pocketlyTheme()
    }
}

private struct Dashboard: View {
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @Query(sort: \Transaction.date, order: .reverse) private var transactions: [Transaction]
    @Query(sort: \FixedExpense.createdAt, order: .reverse) private var fixedExpenses: [FixedExpense]
    @Query(sort: \FutureExpense.expectedDate) private var futureExpenses: [FutureExpense]
    @Query(sort: \Goal.createdAt, order: .reverse) private var goals: [Goal]
    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]
    @Binding var section: HomeView.Section
    let isPreview: Bool
    @State private var date = Date.now
    @State private var addingTransaction = false
    @State private var editingTransaction: Transaction?
    @State private var hidden = false

    private var budget: BudgetCalculationResult {
        BudgetCalculator.calculate(BudgetCalculationInput(
            calculationDate: date, wallets: wallets, transactions: transactions, fixedExpenses: fixedExpenses,
            futureExpenses: futureExpenses, goals: goals, minimumThreshold: settings.first?.minimumThreshold ?? .zero, firstUseDate: settings.first?.createdAt
        ))
    }

    private var recent: [Transaction] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        return Array(transactions.lazy.filter { calendar.startOfDay(for: $0.date) <= today }.prefix(5))
    }

    var body: some View {
        let result = budget
        ScrollView {
            VStack(spacing: 20) {
                dailyAmount(result)
                AccountActions(wallets: WalletOrderService.sortedActiveWallets(wallets), hidden: hidden,
                               add: { addingTransaction = true })
                NavigationLink { StatisticsView() } label: { monthStrip(result) }
                    .buttonStyle(.plain)
                activity
            }
            .frame(maxWidth: 620).padding(.horizontal, 16).padding(.vertical, 12)
            .frame(maxWidth: .infinity)
        }
        .pocketlyScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { Text("Pocketly").font(.title3.bold()) }
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { SettingsView() } label: { Label("Impostazioni", systemImage: "gearshape") }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                NavigationLink { StatisticsView() } label: { Label("Statistiche", systemImage: "chart.bar") }
                NavigationLink { CategoriesView() } label: { Label("Categorie", systemImage: "tag") }
            }
        }
        .sheet(isPresented: $addingTransaction) { NavigationStack { NewTransactionView() } }
        .sheet(item: $editingTransaction) { transaction in
            NavigationStack { EditTransactionView(transaction: transaction) }
        }
        .onChange(of: scenePhase) { _, phase in if phase == .active { date = .now } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in date = .now }
    }

    private func dailyAmount(_ result: BudgetCalculationResult) -> some View {
        VStack(spacing: 0) {
            Button { hidden.toggle() } label: {
                HStack(spacing: 8) {
                    Text("Spendibile oggi").font(.subheadline)
                    Image(systemName: hidden ? "eye.slash" : "eye").font(.footnote)
                }.frame(minHeight: 44).foregroundStyle(PocketlyUI.secondaryText)
            }
            .accessibilityLabel(hidden ? "Mostra gli importi della Home" : "Nascondi gli importi della Home")
            Text(hidden ? "•••••" : MoneyFormatter.string(result.displayDailyBudget))
                .font(.largeTitle.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                .padding(.bottom, 6)
        }
    }

    private func monthStrip(_ result: BudgetCalculationResult) -> some View {
        let deficit = result.shortfall > .zero
        return HStack(spacing: 12) {
            PocketlyRowIcon(systemName: deficit ? "exclamationmark.triangle" : "calendar", tint: PocketlyUI.accent)
            VStack(alignment: .leading, spacing: 5) {
                Text(deficit ? "Impegni scoperti" : "Budget residuo del mese").font(.subheadline.weight(.semibold))
                Text(hidden ? "•••••" : "\(MoneyFormatter.string(deficit ? result.shortfall : result.remainingAvailableBudget)) · \(result.remainingDaysInMonth == 1 ? "ultimo giorno" : "\(result.remainingDaysInMonth) giorni residui")")
                    .font(.footnote).monospacedDigit().foregroundStyle(PocketlyUI.secondaryText)
                if !hidden {
                    ProgressView(value: result.budgetProgress).tint(PocketlyUI.accent)
                        .accessibilityLabel("Limite mensile utilizzato")
                    Text("Spesi \(MoneyFormatter.string(result.freeUnplannedExpensesInCurrentPeriod)) su \(MoneyFormatter.string(max(.zero, result.monthlySpendingLimit)))")
                        .font(.caption).foregroundStyle(PocketlyUI.secondaryText)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(PocketlyUI.accent)
        }.padding(16).pocketlyGlassCard(highlighted: true)
    }

    private var activity: some View {
        let items = recent
        return VStack(spacing: 0) {
            HStack {
                Text("Ultimi movimenti").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Vedi tutti") { section = .movements }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
            }
            if items.isEmpty {
                Button { addingTransaction = true } label: {
                    Label("Registra il primo movimento", systemImage: "plus.circle").frame(minHeight: 52)
                }
            }
            ForEach(items) { transaction in
                if ManualTransactionService.canModify(transaction) {
                    Button { editingTransaction = transaction } label: {
                        PocketlyMovementRow(transaction: transaction, hidden: hidden)
                    }.buttonStyle(.plain)
                } else {
                    PocketlyMovementRow(transaction: transaction, hidden: hidden)
                }
            }
        }.padding(.horizontal, 16).padding(.vertical, 6).pocketlyGlassCard()
    }

}

private struct AccountActions: View {
    let wallets: [Wallet]
    let hidden: Bool
    let add: () -> Void
    @State private var walletID: UUID?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let account = wallets.first { $0.id == walletID } ?? wallets.first
        VStack(spacing: -18) {
            Menu {
                ForEach(wallets) { wallet in
                    Button { walletID = wallet.id } label: {
                        if wallet.id == account?.id { Label(wallet.displayName, systemImage: "checkmark") }
                        else { Text(wallet.displayName) }
                    }
                }
                NavigationLink("Gestisci conti") { WalletOrderView() }
            } label: {
                HStack(spacing: 8) {
                    Text(account?.displayName ?? "Gestisci conti").lineLimit(2)
                    Image(systemName: "chevron.down").font(.caption2.bold())
                    Spacer(minLength: 0)
                    if let account {
                        Text(hidden ? "•••••" : MoneyFormatter.string(account.balance)).monospacedDigit()
                            .lineLimit(1).minimumScaleFactor(0.7).layoutPriority(1)
                    }
                }.foregroundStyle(.white).font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).frame(minHeight: 46).padding(.bottom, 18)
                    .background(PocketlyUI.account, in: RoundedRectangle(cornerRadius: 18))
            }.padding(.horizontal, 12)
            GlassEffectContainer(spacing: 8) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: typeSize.isAccessibilitySize ? 2 : 4), spacing: 12) {
                    Button(action: add) { action("Aggiungi", "plus", primary: true) }
                        .accessibilityLabel("Nuovo movimento")
                    NavigationLink { PurchaseSimulatorView() } label: { action("Simula", "plus.forwardslash.minus") }
                    NavigationLink { WalletOrderView() } label: { action("Conti", "wallet.bifold") }
                    NavigationLink { SavingsHistoryView() } label: { action("Risparmio", "chart.line.uptrend.xyaxis") }
                }.buttonStyle(.plain).padding(.vertical, 14).padding(.horizontal, 6)
            }
            .background(PocketlyUI.actionTray, in: RoundedRectangle(cornerRadius: 22))
            .overlay { RoundedRectangle(cornerRadius: 22).strokeBorder(PocketlyUI.stroke).allowsHitTesting(false) }
        }
    }

    private func action(_ title: String, _ symbol: String, primary: Bool = false) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol).font(.title3.weight(.medium)).frame(width: 48, height: 48)
                .glassEffect(.regular.tint(primary ? PocketlyUI.controlTint : nil).interactive(), in: .circle)
            Text(title).font(.caption.weight(.medium)).multilineTextAlignment(.center)
        }.foregroundStyle(.white).frame(maxWidth: .infinity).contentShape(Rectangle())
    }
}

#if DEBUG
@MainActor
enum PocketlyDemo {
    static let isEnabled = ProcessInfo.processInfo.arguments.contains("-pocketly-demo")
    static let container: ModelContainer = {
        let container = try! ModelContainer(
            for: Wallet.self, Transaction.self, FixedExpense.self, FutureExpense.self,
            Goal.self, MonthlySnapshot.self, MacroCategory.self, SubCategory.self, AppSettings.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let account = Wallet(name: "Conto principale", kind: .mainAccount, balance: 2560, sortOrder: 0)
        context.insert(account)
        context.insert(Wallet(name: "Contanti", kind: .cash, balance: 120, sortOrder: 1))
        context.insert(AppSettings(minimumThreshold: 700, onboardingCompleted: true))
        context.insert(Transaction(type: .expense, amount: 34.50, wallet: account, note: "Pausa pranzo"))
        context.insert(Transaction(type: .income, amount: 240, wallet: account, note: "Rimborso"))
        context.insert(Transaction(type: .expense, amount: 18, wallet: account, note: "Libreria"))
        context.insert(FixedExpense(name: "Affitto", amount: 750, wallet: account))
        context.insert(Goal(name: "Viaggio", targetAmount: 1800, savedAmount: 630))
        try! context.save()
        return container
    }()
}

#Preview("Pocketly · demo") {
    HomeView(isPreview: true).modelContainer(PocketlyDemo.container)
}
#endif
