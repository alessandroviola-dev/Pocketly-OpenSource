//
//  BiometricAuthService.swift
//  NoraApp
//
//  Created by Codex on 17/05/26.
//

import LocalAuthentication

struct BiometricAuthService {
    var isAvailable: Bool {
        LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    func authenticate() async -> Bool {
        let context = LAContext()
        context.localizedCancelTitle = "Annulla"
        let policy: LAPolicy = .deviceOwnerAuthentication

        var error: NSError?
        guard context.canEvaluatePolicy(policy, error: &error) else {
            return false
        }

        return await withCheckedContinuation { continuation in
            context.evaluatePolicy(
                policy,
                localizedReason: "Sblocca Pocketly per accedere ai tuoi dati finanziari locali."
            ) { success, _ in
                continuation.resume(returning: success)
            }
        }
    }
}
