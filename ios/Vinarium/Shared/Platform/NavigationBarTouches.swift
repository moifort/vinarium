import SwiftUI
import UIKit

extension View {
    /// Lets the taps through the navigation bar while `isEnabled` is false. A bar whose items
    /// only faded still answers over its whole width, by scrolling the page to its top.
    func navigationBarTouches(_ isEnabled: Bool) -> some View {
        background { NavigationBarTouches(isEnabled: isEnabled).accessibilityHidden(true) }
    }
}

private struct NavigationBarTouches: UIViewControllerRepresentable {
    let isEnabled: Bool

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.isEnabled = isEnabled
    }

    /// The bar is shared by the whole stack: a page pushed over this one gets it back whole.
    final class Controller: UIViewController {
        var isEnabled = true {
            didSet { if isOnScreen { apply(isEnabled) } }
        }
        private var isOnScreen = false

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            isOnScreen = true
            apply(isEnabled)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            apply(true)
            isOnScreen = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            isOnScreen = true
            apply(isEnabled)
            // The navigation controller gives the bar its touches back as a pop ends, after this.
            Task {
                guard isOnScreen else { return }
                apply(isEnabled)
            }
        }

        private func apply(_ enabled: Bool) {
            navigationController?.navigationBar.isUserInteractionEnabled = enabled
        }
    }
}

#Preview {
    NavigationStack {
        Text(verbatim: "Page")
            .navigationTitle(Text(verbatim: "Titre"))
            .navigationBarTouches(false)
    }
}
