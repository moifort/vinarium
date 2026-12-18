import SwiftUI

/// A photo or the first page of a PDF. Keep the file name available to VoiceOver.
struct AttachmentThumbnail: View {
    let attachment: BeverageAttachment
    var size = CGSize(width: 53, height: 53)
    var cornerRadius: CGFloat = 11

    @State private var loadedImage: UIImage?
    @State private var failed = false

    private var isPDF: Bool { attachment.contentType == "application/pdf" }
    private var canPreview: Bool { attachment.kind == .image || isPDF }

    var body: some View {
        Group {
            if let image = loadedImage ?? AttachmentImageCache.shared.cachedInMemory(id: attachment.id) {
                Image(uiImage: image).resizable().scaledToFill()
            } else if failed || !canPreview {
                Image(systemName: attachment.kind == .image ? "photo" : "doc.text")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            } else {
                ProgressView()
            }
        }
        .frame(width: size.width, height: size.height)
        .background(Color(.secondarySystemBackground))
        .overlay(alignment: .bottomTrailing) {
            if isPDF {
                Text(verbatim: "PDF")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 3)
                    .padding(.vertical, 1)
                    .background(Color.red, in: .rect(cornerRadius: 3))
                    .padding(4)
            }
        }
        .clipShape(.rect(cornerRadius: cornerRadius))
        .contentShape(.rect)
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(Color(.separator), lineWidth: 0.5)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: attachment.fileName))
        .task(id: attachment.url) {
            guard canPreview else { return }
            failed = false
            loadedImage = await AttachmentImageCache.shared.image(
                id: attachment.id, url: attachment.url, isPDF: isPDF
            )
            failed = loadedImage == nil
        }
    }
}

#Preview("Document") {
    AttachmentThumbnail(attachment: BeverageAttachment(
        id: "document", kind: .document, fileName: "facture.pdf", contentType: "application/pdf",
        size: 88_000, url: URL(string: "https://example.com/facture.pdf")!, createdAt: .now
    ))
    .padding()
}
