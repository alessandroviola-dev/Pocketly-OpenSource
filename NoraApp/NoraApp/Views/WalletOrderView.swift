import SwiftData
import SwiftUI

struct WalletOrderView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Wallet.sortOrder) private var wallets: [Wallet]
    @State private var orderFailed = false

    private var orderedWallets: [Wallet] {
        WalletOrderService.sortedActiveWallets(wallets)
    }

    private var archivedWallets: [Wallet] {
        wallets
            .filter(\.isArchived)
            .sorted { lhs, rhs in
                if lhs.updatedAt != rhs.updatedAt {
                    return lhs.updatedAt > rhs.updatedAt
                }

                return lhs.displayName < rhs.displayName
            }
    }

    var body: some View {
        List {
            if !orderedWallets.isEmpty {
                PocketlySummary(symbol: "wallet.bifold", title: "Saldo complessivo",
                                amount: orderedWallets.reduce(Decimal.zero) { $0 + $1.balance },
                                detail: "Conti attivi: \(orderedWallets.count)")
            }
            Section {
                if orderedWallets.isEmpty {
                    Text("Nessun conto attivo")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(orderedWallets.enumerated()), id: \.element.id) { index, wallet in
                        walletRow(wallet, index: index)
                    }
                }
            } header: {
                Text("Attivi")
            } footer: {
                Text("Il primo conto appare nella Home. Cambiare l’ordine non modifica i saldi.")
            }

            if !archivedWallets.isEmpty {
                Section("Archiviati") {
                    ForEach(archivedWallets) { wallet in
                        NavigationLink {
                            EditWalletView(wallet: wallet)
                        } label: {
                            archivedWalletRow(wallet)
                        }
                    }
                }
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Gestione conti")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    NewWalletView()
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Aggiungi conto")
            }
        }
        .alert("Ordine non salvato", isPresented: $orderFailed) {
            Button("OK", role: .cancel) { }
        } message: { Text("Non è stato possibile aggiornare l’ordine dei conti. Riprova.") }
    }

    private func walletRow(_ wallet: Wallet, index: Int) -> some View {
        HStack(spacing: 12) {
            NavigationLink {
                EditWalletView(wallet: wallet)
            } label: {
                walletLabel(wallet)
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 8) {
                Button {
                    move(wallet, by: -1)
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.bold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Sposta in alto")
                .disabled(index == 0)

                Button {
                    move(wallet, by: 1)
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.bold))
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Sposta in basso")
                .disabled(index == orderedWallets.count - 1)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.primary)
        }
        .pocketlyListRowCard()
    }

    private func walletLabel(_ wallet: Wallet) -> some View {
        HStack(spacing: 12) {
            PocketlyRowIcon(systemName: iconName(for: wallet), tint: tint(for: wallet))

            VStack(alignment: .leading, spacing: 3) {
                Text(wallet.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text(walletSubtitle(for: wallet))
                    .font(.caption)
                    .foregroundStyle(PocketlyUI.secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
    }

    private func archivedWalletRow(_ wallet: Wallet) -> some View {
        HStack(spacing: 12) {
            PocketlyRowIcon(systemName: iconName(for: wallet), tint: PocketlyUI.secondaryText)

            VStack(alignment: .leading, spacing: 3) {
                Text(wallet.displayName)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Text("Archiviato")
                    .font(.caption)
                    .foregroundStyle(PocketlyUI.secondaryText)
            }
        }
        .pocketlyListRowCard()
    }

    private func move(_ wallet: Wallet, by offset: Int) {
        var ordered = orderedWallets
        guard
            let currentIndex = ordered.firstIndex(where: { $0.id == wallet.id })
        else {
            return
        }

        let targetIndex = currentIndex + offset
        guard ordered.indices.contains(targetIndex) else {
            return
        }

        ordered.swapAt(currentIndex, targetIndex)
        do { try WalletOrderService.applyOrder(ordered, modelContext: modelContext) }
        catch { orderFailed = true }
    }

    private func iconName(for wallet: Wallet) -> String {
        switch wallet.kind {
        case .mainAccount:
            return "building.columns"
        case .cash:
            return "banknote"
        case .custom:
            return "creditcard"
        }
    }

    private func tint(for wallet: Wallet) -> Color {
        switch wallet.kind {
        case .mainAccount:
            return PocketlyUI.accent
        case .cash:
            return PocketlyUI.incomeGreen
        case .custom:
            return PocketlyUI.accent
        }
    }

    private func walletSubtitle(for wallet: Wallet) -> String {
        wallet.kindTitle
    }
}
