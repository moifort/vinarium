import SwiftUI

/// One tile in the attachment gallery: the photo itself, or the name of a
/// document under a page icon. Photos are cached by their stable attachment id
/// rather than by their rotating signed URL.
struct AttachmentThumbnail: View {
    var cacheKey: String? = nil
    let kind: BeverageAttachment.Kind
    let fileName: String
    let url: URL
    /// The sheet uses a smaller square than the edit form.
    var size = CGSize(width: 84, height: 84)
    var cornerRadius: CGFloat = 10

    @State private var loadedImage: UIImage?
    @State private var failed = false

    private var effectiveKey: String { cacheKey ?? url.path }

    var body: some View {
        Group {
            switch kind {
            case .image:
                if let image = loadedImage ?? AttachmentImageCache.shared.cachedInMemory(id: effectiveKey) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else if failed {
                    placeholder(systemImage: "photo", caption: nil)
                } else {
                    ProgressView()
                }
            case .document:
                placeholder(systemImage: "doc.text", caption: fileName)
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(.secondarySystemBackground))
        .clipShape(.rect(cornerRadius: cornerRadius))
        .contentShape(.rect)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .stroke(Color(.separator), lineWidth: 0.5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: fileName))
        .task(id: effectiveKey) {
            guard kind == .image else { return }
            if let hit = AttachmentImageCache.shared.cachedInMemory(id: effectiveKey) {
                loadedImage = hit
                return
            }
            if let image = await AttachmentImageCache.shared.image(id: effectiveKey, url: url) {
                loadedImage = image
            } else {
                failed = true
            }
        }
    }

    private func placeholder(systemImage: String, caption: String?) -> some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 6) {
                Image(systemName: systemImage).font(.title2)
                if let caption {
                    Text(verbatim: caption)
                }
            }
            if let caption {
                Text(verbatim: caption)
            }
        }
        .font(.caption2)
        .lineLimit(2)
        .multilineTextAlignment(.center)
        .foregroundStyle(.secondary)
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

#Preview("Document") {
    AttachmentThumbnail(
        kind: .document,
        fileName: "facture-margaux-2018.pdf",
        url: URL(string: "https://example.com/f.pdf")!
    )
    .padding()
}
