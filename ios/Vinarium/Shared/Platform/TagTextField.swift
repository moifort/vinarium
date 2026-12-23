import SwiftUI
import UIKit

/// A text field that tells when delete is pressed with nothing left to delete, which
/// SwiftUI's own does not: a field holding tags then removes the last one.
struct TagTextField: UIViewRepresentable {
    let prompt: String
    /// What VoiceOver reads once tags have taken the prompt's place.
    let label: String
    @Binding var text: String
    @Binding var isFocused: Bool
    let identifier: String
    var onDeleteBack: () -> Void = {}
    var onSubmit: () -> Void = {}

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = context.coordinator
        field.font = .preferredFont(forTextStyle: .body)
        field.adjustsFontForContentSizeCategory = true
        field.returnKeyType = .search
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.edited), for: .editingChanged)
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        field.onDeleteBack = onDeleteBack
        if field.text != text { field.text = text }
        field.placeholder = prompt
        field.accessibilityLabel = prompt.isEmpty ? label : nil
        field.accessibilityIdentifier = identifier
        guard isFocused != field.isFirstResponder else { return }
        // Changing the first responder here would write the state being read.
        let wanted = isFocused
        Task { @MainActor in
            guard context.coordinator.parent.isFocused == wanted, field.isFirstResponder != wanted else { return }
            if wanted { field.becomeFirstResponder() } else { field.resignFirstResponder() }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        let natural = uiView.intrinsicContentSize
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? natural.width
        return CGSize(width: width, height: max(44, natural.height))
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Field: UITextField {
        var onDeleteBack: () -> Void = {}

        override func deleteBackward() {
            let wasEmpty = text?.isEmpty ?? true
            super.deleteBackward()
            if wasEmpty { onDeleteBack() }
        }
    }

    @MainActor
    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: TagTextField

        init(parent: TagTextField) { self.parent = parent }

        @objc func edited(_ field: UITextField) { parent.text = field.text ?? "" }

        func textFieldDidBeginEditing(_ field: UITextField) {
            if !parent.isFocused { parent.isFocused = true }
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            if parent.isFocused { parent.isFocused = false }
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            parent.onSubmit()
            return false
        }
    }
}

#Preview {
    @Previewable @State var text = ""
    @Previewable @State var isFocused = false
    TagTextField(prompt: "Vin, domaine", label: "Vin, domaine", text: $text, isFocused: $isFocused, identifier: "preview")
        .frame(height: 44)
        .padding()
}
