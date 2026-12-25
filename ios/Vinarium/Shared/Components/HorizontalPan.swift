import SwiftUI
import UIKit

/// A pan that begins only when the finger sets off sideways. A SwiftUI `DragGesture`
/// cannot refuse a direction: inside a scroll view it takes a vertical drag too, and the
/// page stays still under the finger.
struct HorizontalPan: UIGestureRecognizerRepresentable {
    /// The finger's position in the view, as it moves.
    let onChanged: (CGPoint) -> Void
    /// Where the finger lifted; `nil` when the system took the touch away.
    let onEnded: (CGPoint?) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed: onChanged(context.converter.localLocation)
        case .ended: onEnded(context.converter.localLocation)
        case .cancelled, .failed: onEnded(nil)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}
