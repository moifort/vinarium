import Foundation
import Sentry

/// Gives each app hang the issue of what blocked it. Sentry groups by the app's own
/// frames, and a main thread stuck inside a system framework has only `main` to show:
/// without this, every such hang lands in one issue, and an unrelated one reopens a
/// hang that was fixed.
///
/// A free function on purpose: Sentry calls it from a background queue, where a
/// closure written in `VinariumApp` would carry the main actor and trap.
nonisolated func groupHangByBlocker(_ event: Event) -> Event? {
    guard let hang = event.exceptions?.first, hang.mechanism?.type == "AppHang",
          let blocker = hangBlocker(in: hang.stacktrace?.frames.compactMap(\.package) ?? [])
    else { return event }
    event.fingerprint = ["{{ default }}", blocker]
    return event
}

/// The innermost library that says something about the wait, from the image paths of
/// a stack ordered from caller to callee. The kernel, the locks, the Objective-C
/// runtime and the run loop end nearly every blocked stack, so they are passed over.
nonisolated func hangBlocker(in packages: [String]) -> String? {
    packages.reversed()
        .first { !$0.hasPrefix("/usr/lib/") && !plumbing.contains(($0 as NSString).lastPathComponent) }
        .map { ($0 as NSString).lastPathComponent }
}

private let plumbing: Set<String> = ["CoreFoundation", "Foundation"]
