import Sentry
import XCTest
@testable import Vinarium

/// The two stacks are the ones VINARIUM-IOS-4 received: the camera released on the
/// main thread, then a launch stuck in Guided Access, filed as its regression.
final class HangGroupingTests: XCTestCase {
    private let app = "/private/var/containers/Bundle/Application/0/Vinarium.app/Vinarium"
    private let foundation = "/System/Library/Frameworks/Foundation.framework/Foundation"
    private let coreFoundation = "/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation"
    private let kernel = "/usr/lib/system/libsystem_kernel.dylib"

    private var camera: [String] {
        [app, "/System/Library/PrivateFrameworks/AVFCapture.framework/AVFCapture",
         "/System/Library/PrivateFrameworks/AVFCore.framework/AVFCore", coreFoundation, kernel]
    }

    private var guidedAccess: [String] {
        [app, "/System/Library/AccessibilityBundles/GAXClient.bundle/GAXClient", foundation, coreFoundation,
         "/System/Library/AccessibilityBundles/GAXClient.bundle/GAXClient",
         "/usr/lib/objc/libobjcMsgSend.dylib", "/usr/lib/libobjc.A.dylib", kernel]
    }

    private func event(_ packages: [String], mechanism: String = "AppHang") -> Event {
        let exception = Exception(value: "App hanging", type: "App Hang Fully Blocked")
        exception.mechanism = Mechanism(type: mechanism)
        exception.stacktrace = SentryStacktrace(
            frames: packages.map { package in
                let frame = Frame()
                frame.package = package
                return frame
            },
            registers: [:]
        )
        let event = Event(level: .error)
        event.exceptions = [exception]
        return event
    }

    func testHangsBlockedInDifferentFrameworksAreSeparateIssues() {
        XCTAssertEqual(groupHangByBlocker(event(camera))?.fingerprint, ["{{ default }}", "AVFCore"])
        XCTAssertEqual(groupHangByBlocker(event(guidedAccess))?.fingerprint, ["{{ default }}", "GAXClient"])
    }

    func testAHangInTheAppsOwnCodeNamesTheApp() {
        XCTAssertEqual(hangBlocker(in: [app, foundation, kernel]), "Vinarium")
    }

    func testAnythingElseIsSentWithSentrysOwnGrouping() {
        let error = groupHangByBlocker(event(camera, mechanism: "NSError"))
        XCTAssertNotNil(error)
        XCTAssertNil(error?.fingerprint)
        let bare = groupHangByBlocker(event([kernel]))
        XCTAssertNotNil(bare)
        XCTAssertNil(bare?.fingerprint)
    }
}
