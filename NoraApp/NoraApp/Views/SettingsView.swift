import SwiftData
import SwiftUI

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var wallets: [Wallet]
    @Query private var transactions: [Transaction]
    @Query private var fixedExpenses: [FixedExpense]
    @Query private var futureExpenses: [FutureExpense]
    @Query private var goals: [Goal]
    @Query(sort: \AppSettings.createdAt) private var settings: [AppSettings]

    @State private var minimumThresholdText = ""
    @State private var themeRGB = PocketlyTheme.shared.palette.rgb
    @State private var loaded = false
    @State private var faceIDEnabled = false
    @State private var widgetPrivacyEnabled = true
    @State private var errorMessage: String?
    @State private var showingResetAlert = false
    @State private var showingSavedConfirmation = false

    private let notificationService = LocalNotificationService()
    private let calendarService = CalendarEventService()

    private var appSettings: AppSettings? {
        settings.first
    }

    var body: some View {
        Form {
            Section("Budget e accesso") {
                PocketlyMoneyField(title: "Soglia minima", text: $minimumThresholdText)
                Toggle(isOn: $faceIDEnabled) { Label("Face ID", systemImage: "faceid") }
            }

            ThemeSelection(rgb: $themeRGB)

            Section("Widget") {
                Toggle("Nascondi dati nel widget", isOn: $widgetPrivacyEnabled)
                Text("Se disattivato, il widget mostra budget e saldo del primo conto anche quando Face ID protegge l’app.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Informazioni") {
                NavigationLink { PrivacySupportView() } label: {
                    Label("Privacy e assistenza", systemImage: "hand.raised")
                }
            }

            Section("Gestione") {
                NavigationLink {
                    CategoriesView()
                } label: {
                    Label("Categorie", systemImage: "tag")
                }

                NavigationLink {
                    WalletOrderView()
                } label: {
                    Label("Conti e ordine", systemImage: "rectangle.stack")
                }
            }

            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(PocketlyUI.expenseRed)
                }
            }

            Section {
                Button("Salva modifiche") {
                    save()
                }
                .buttonStyle(PocketlyPrimaryButtonStyle())
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }

            Section {
                Button("Reset dati locali", role: .destructive) {
                    showingResetAlert = true
                }
                .frame(maxWidth: .infinity)
            }
        }
        .pocketlyFormStyle()
        .navigationTitle("Impostazioni")
        .onAppear(perform: loadValues)
        .alert("Cancellare tutti i dati locali?", isPresented: $showingResetAlert) {
            Button("Annulla", role: .cancel) { }
            Button("Cancella dati", role: .destructive) {
                resetLocalData()
            }
        } message: {
            Text("Elimina l’archivio locale e i promemoria. Controlla gli eventi in Calendario se l’accesso è limitato. I backup precedenti non cambiano.")
        }
        .alert("Modifiche salvate correttamente", isPresented: $showingSavedConfirmation) {
            Button("OK", role: .cancel) { }
        }
    }

    private func loadValues() {
        guard !loaded else { return }
        loaded = true

        minimumThresholdText = "\(appSettings?.minimumThreshold ?? .zero)"
        faceIDEnabled = appSettings?.faceIDEnabled ?? false
        widgetPrivacyEnabled = appSettings?.widgetPrivacyEnabled != false || !NoraWidgetSnapshotStore.consent
    }

    private func save() {
        guard let minimumThreshold = DecimalInputParser.validatedAmount(from: minimumThresholdText),
              minimumThreshold >= .zero else {
            errorMessage = "Inserisci una soglia valida, maggiore o uguale a zero."
            return
        }

        guard !faceIDEnabled || appSettings?.faceIDEnabled == true || BiometricAuthService().isAvailable else {
            errorMessage = "Prima di attivare il blocco, configura un codice di sblocco sull’iPhone."
            return
        }
        if !widgetPrivacyEnabled && !NoraWidgetSnapshotStore.consent && !WidgetSnapshotService.clear() {
            errorMessage = "Non è possibile attivare il widget ora. Verifica l’App Group."
            return
        }
        let now = Date()
        upsertSettings(minimumThreshold: minimumThreshold, now: now)
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            errorMessage = "Non è stato possibile salvare le modifiche."
            return
        }

        NoraWidgetSnapshotStore.consent = !widgetPrivacyEnabled
        PocketlyTheme.shared.save(themeRGB)
        let updated = WidgetSnapshotService.refresh(
            wallets: wallets,
            transactions: transactions,
            fixedExpenses: fixedExpenses,
            futureExpenses: futureExpenses,
            goals: goals,
            settings: settings
        )
        guard updated else {
            errorMessage = "Impostazioni salvate. Widget non aggiornato: controlla l’App Group. Se mostra dati privati, rimuovilo dalla schermata Home."
            return
        }
        errorMessage = nil
        showingSavedConfirmation = true
    }

    private func resetLocalData() {
        do {
            try LocalReset.run(in: modelContext, clearWidget: WidgetSnapshotService.clear) { recurring, single in
                notificationService.cancelAllNoraNotifications()
                recurring.forEach { calendarService.removeSavedEvent($0, repeating: true) }
                single.forEach { calendarService.removeSavedEvent($0, repeating: false) }
                PocketlyTheme.shared.save(PocketlyPalette.original)
                if !calendarService.retryRemovals() {
                    NotificationCenter.default.post(name: .pocketlyCalendarCleanupFailed, object: nil)
                }
            }
        } catch LocalReset.Failure.widget {
            errorMessage = "Reset interrotto: impossibile pulire il widget. Rimuovilo dalla schermata Home e riprova."
        } catch {
            widgetPrivacyEnabled = true
            errorMessage = "Dati non cancellati. Widget nascosto per sicurezza. Riprova."
        }
    }

    private func upsertSettings(minimumThreshold: Decimal, now: Date) {
        if let appSettings {
            appSettings.minimumThreshold = minimumThreshold
            appSettings.currency = NoraDefaults.currency
            appSettings.faceIDEnabled = faceIDEnabled
            appSettings.widgetPrivacyEnabled = widgetPrivacyEnabled
            appSettings.onboardingCompleted = true
            appSettings.updatedAt = now
        } else {
            modelContext.insert(
                AppSettings(
                    minimumThreshold: minimumThreshold,
                    currency: NoraDefaults.currency,
                    faceIDEnabled: faceIDEnabled,
                    widgetPrivacyEnabled: widgetPrivacyEnabled,
                    onboardingCompleted: true,
                    createdAt: now,
                    updatedAt: now
                )
            )
        }
    }
}
