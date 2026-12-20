import SwiftUI
import UIKit

/// A sheet is presented above the SwiftUI root. Cover the whole application window
/// synchronously before iOS takes its switcher snapshot, including presented sheets.
struct ScenePrivacyShield: UIViewRepresentable {
    func makeUIView(context: Context) -> Observer { Observer() }
    func updateUIView(_ uiView: Observer, context: Context) {}

    final class Observer: UIView {
        private let cover = UIView()
        override func didMoveToWindow() {
            super.didMoveToWindow()
            cover.removeFromSuperview()
            let center = NotificationCenter.default
            center.removeObserver(self)
            guard let scene = window?.windowScene else { return }
            center.addObserver(self, selector: #selector(hideContent), name: UIScene.willDeactivateNotification, object: scene)
            center.addObserver(self, selector: #selector(showContent), name: UIScene.didActivateNotification, object: scene)
            if scene.activationState != .foregroundActive { hideContent() }
        }
        @objc private func hideContent() {
            guard let window else { return }
            cover.frame = window.bounds
            cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            cover.backgroundColor = .systemBackground
            cover.accessibilityViewIsModal = true
            window.addSubview(cover)
        }
        @objc private func showContent() { cover.removeFromSuperview() }
    }
}
