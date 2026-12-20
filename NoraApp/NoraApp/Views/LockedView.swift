import SwiftUI

struct LockedView: View {
    let isAuthenticating: Bool
    let errorMessage: String?
    let buttonTitle: String
    let retry: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                PocketlyIntro(symbol: "faceid", title: "Pocketly è bloccata",
                              detail: "Usa Face ID o il codice del dispositivo per accedere.")
                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(PocketlyUI.expenseRed)
                        .multilineTextAlignment(.center)
                }
                Button(action: retry) {
                    if isAuthenticating {
                        ProgressView().tint(.white).accessibilityLabel("Autenticazione in corso")
                    } else {
                        Label(buttonTitle, systemImage: "lock.open")
                    }
                }
                .buttonStyle(PocketlyPrimaryButtonStyle()).disabled(isAuthenticating)
            }
            .padding(24).frame(maxWidth: 380).pocketlyGlassCard().padding(20)
        }
        .defaultScrollAnchor(.center, for: .alignment)
        .frame(maxWidth: .infinity).pocketlyScreenBackground()
    }
}
