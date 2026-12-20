import SwiftUI

struct PrivacySupportView: View {
    var body: some View {
        List {
            Section("Informativa sulla privacy · 19 dicembre 2026") {
                Text("Pocketly di Alessandro Viola calcola il budget sul dispositivo. Conti, movimenti, note, obiettivi e preferenze restano nell’archivio locale. Non c’è un account Pocketly, né accesso alla banca, pubblicità o tracciamento. L’app non invia l’archivio allo sviluppatore.")
                Text("Il sistema può includere l’archivio nei backup locali o iCloud secondo le tue impostazioni. Conserva un backup protetto prima di cambiare dispositivo. Non disinstallare l’app per risolvere un problema.")
            }
            Section("Permessi facoltativi") {
                Text("Face ID o il codice del dispositivo proteggono l’accesso all’app, non i widget. Pocketly riceve solo l’esito. I dati del widget sono nascosti finché non scegli di mostrarli. Il riepilogo condiviso include il saldo del primo conto. iOS può mostrare per un po’ una copia precedente: rimuovi il widget se necessario.")
                Text("Le notifiche locali sono generiche. Se attivi Calendario, il titolo e la data della scadenza possono essere visibili anche in calendari condivisi o sincronizzati. Serve accesso completo per ritrovare, aggiornare e rimuovere gli eventi creati da Pocketly. Puoi revocare i permessi in Impostazioni di iOS.")
            }
            Section("Conservazione e cancellazione") {
                Text("I dati restano fino alla cancellazione. Usa Impostazioni → Reset dati locali per eliminare l’archivio. I backup precedenti non cambiano. Se un calendario non è accessibile, controlla ed elimina gli eventuali eventi residui in Calendario.")
            }
            Section("Assistenza e privacy") {
                Text("Per problemi di accesso verifica il codice e i permessi di iOS. Per assistenza indica versione dell’app e sistema, senza allegare movimenti, screenshot finanziari o credenziali. Se scrivi, il destinatario riceve indirizzo e testo per risponderti. Puoi richiederne la cancellazione.")
                Link("hello@alessandroviola.dev", destination: URL(string: "mailto:hello@alessandroviola.dev?subject=Pocketly")!)
            }
        }
        .pocketlyListStyle()
        .navigationTitle("Privacy e assistenza")
    }
}
