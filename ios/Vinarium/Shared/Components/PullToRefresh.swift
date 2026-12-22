import SwiftUI

extension View {
    /// `.refreshable`, its work carried through to the end. SwiftUI cancels the refresh's
    /// task as soon as the page redraws, which the load itself causes by saying it began:
    /// the request was called off and the pull brought nothing back. The work runs in a
    /// task of its own, and the spinner stays until it is done.
    func pullToRefresh(_ action: @escaping @MainActor () async -> Void) -> some View {
        refreshable { await Task { await action() }.value }
    }
}

#Preview {
    @Previewable @State var pulls = 0
    ScrollView {
        Text(verbatim: "\(pulls)")
            .frame(maxWidth: .infinity)
            .padding(.top, 40)
    }
    .pullToRefresh {
        try? await Task.sleep(for: .seconds(1))
        pulls += 1
    }
}
