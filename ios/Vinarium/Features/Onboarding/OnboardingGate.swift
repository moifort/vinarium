import Foundation
import Observation

/// Decides, once a Firebase user is signed in, whether to show the onboarding
/// wizard or the main app. Reads `me` at launch, along with the plan and the
/// allowance; `onboardingCompleted` drives the choice. Remembers completion per
/// Firebase uid so a returning user mounts `ContentView` immediately behind the
/// curtain in parallel with the launch query instead of waiting sequentially.
@MainActor
@Observable
final class OnboardingGate {
    enum State: Equatable {
        case loading
        case required
        case ready
        case failed(String)
    }

    private static let completedUIDKey = "vinarium.onboardingCompletedUID"
    private static let cachedFirstNameKey = "vinarium.cachedFirstName"

    private(set) var state: State = .loading
    /// Whether the signed-in account may see the admin surfaces. Rides the same
    /// launch `me` query, so non-admins cost no extra call: the toolbar button and the
    /// settings row are simply absent for them.
    private(set) var isAdmin = false
    /// The account's first name from the launch query, so Profile and Sharing
    /// settings open with it already known instead of waiting on a second `me` call.
    private(set) var firstName: String?

    /// Returns what the launch query read, so the caller can hand the plan and
    /// the allowance on without asking the server a second time; nil on failure.
    @discardableResult
    func refresh(uid: String? = nil) async -> LaunchState? {
        let alreadyOnboarded = uid != nil && UserDefaults.standard.string(forKey: Self.completedUIDKey) == uid
        if alreadyOnboarded {
            firstName = UserDefaults.standard.string(forKey: Self.cachedFirstNameKey)
            state = .ready
        } else {
            state = .loading
        }
        do {
            let launch = try await OnboardingAPI.launch()
            isAdmin = launch.me.isAdmin
            firstName = launch.me.firstName
            if let uid, launch.me.onboardingCompleted {
                UserDefaults.standard.set(uid, forKey: Self.completedUIDKey)
                UserDefaults.standard.set(launch.me.firstName, forKey: Self.cachedFirstNameKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.completedUIDKey)
            }
            state = launch.me.onboardingCompleted ? .ready : .required
            return launch
        } catch {
            // If we already resumed on cached onboarding state, stay in the app
            // rather than kicking the user to a blank error screen.
            if !alreadyOnboarded {
                state = .failed(reportError(error))
            } else {
                _ = reportError(error)
            }
            return nil
        }
    }

    /// Called by the wizard on success to enter the app without a re-fetch.
    func markCompleted(uid: String? = nil) {
        if let uid {
            UserDefaults.standard.set(uid, forKey: Self.completedUIDKey)
        }
        state = .ready
    }

    /// Clear the resolved state on sign-out so a different account signing in next
    /// never sees the previous user's state for a frame before `refresh()` runs.
    func reset() {
        state = .loading
        isAdmin = false
        firstName = nil
        UserDefaults.standard.removeObject(forKey: Self.completedUIDKey)
        UserDefaults.standard.removeObject(forKey: Self.cachedFirstNameKey)
    }
}
