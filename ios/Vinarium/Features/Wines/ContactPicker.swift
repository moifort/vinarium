import SwiftUI
import ImageIO
@preconcurrency import ContactsUI

struct ContactPicker: UIViewControllerRepresentable {
    private let includeThumbnail: Bool
    private let selection: (TastingCompanion) -> Void

    init(onSelect: @escaping (String) -> Void) {
        includeThumbnail = false
        selection = { onSelect($0.name) }
    }

    init(includeThumbnail: Bool, onSelect: @escaping (TastingCompanion) -> Void) {
        self.includeThumbnail = includeThumbnail
        selection = onSelect
    }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    @MainActor final class Coordinator: NSObject, @preconcurrency CNContactPickerDelegate {
        let parent: ContactPicker

        init(parent: ContactPicker) {
            self.parent = parent
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let name = CNContactFormatter.string(from: contact, style: .fullName)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !name.isEmpty else { return }
            var thumbnail: Data?
            if parent.includeThumbnail, contact.isKeyAvailable(CNContactThumbnailImageDataKey) {
                thumbnail = contact.thumbnailImageData
            }
            if parent.includeThumbnail, thumbnail == nil, contact.isKeyAvailable(CNContactImageDataKey),
               let data = contact.imageData,
               let source = CGImageSourceCreateWithData(data as CFData, nil) {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 120,
                ]
                if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                    thumbnail = UIImage(cgImage: image).jpegData(compressionQuality: 0.85)
                }
            }
            parent.selection(TastingCompanion(name: name, thumbnail: thumbnail))
        }
    }
}
