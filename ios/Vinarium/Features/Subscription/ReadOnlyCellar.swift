import Foundation
import os

/// Whether the app is only being looked at: an account whose subscription ended opened its
/// cellar from the wall. Read by the one helper every mutation goes through, which refuses the
/// change before it leaves the phone and posts `vinariumSubscriptionNeeded`.
enum ReadOnlyCellar {
    private static let state = OSAllocatedUnfairLock(initialState: false)

    static var isOn: Bool {
        get { state.withLock { $0 } }
        set { state.withLock { $0 = newValue } }
    }
}

extension Notification.Name {
    /// A change was attempted without a subscription: the wall comes back.
    static let vinariumSubscriptionNeeded = Notification.Name("VinariumSubscriptionNeeded")
}
