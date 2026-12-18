import SwiftUI

/// A day's attachments in the unfolded wine history.
struct AttachmentShelf: View {
    let attachments: [BeverageAttachment]
    /// False on a housemate's bottle: their files are readable, not editable.
    let canEdit: Bool
    var onOpen: (BeverageAttachment) -> Void = { _ in }
    var onDelete: (BeverageAttachment) -> Void = { _ in }

    static let tile = CGSize(width: 53, height: 53)

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 7) {
                ForEach(attachments) { attachment in
                    Button { onOpen(attachment) } label: {
                        AttachmentThumbnail(
                            attachment: attachment,
                            size: Self.tile,
                            cornerRadius: 11
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        if canEdit {
                            Button("Supprimer", systemImage: "trash", role: .destructive) {
                                onDelete(attachment)
                            }
                        }
                    }
                    .accessibilityIdentifier("attachment-\(attachment.id)")
                }
            }
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
    }
}

#Preview("Shelf") {
    AttachmentShelf(
        attachments: [
            BeverageAttachment(
                id: "1", kind: .document, fileName: "facture.pdf", contentType: "application/pdf",
                size: 88_000, url: URL(string: "https://example.com/facture.pdf")!, createdAt: Date()
            ),
        ],
        canEdit: true
    )
}
