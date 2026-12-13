import SwiftUI

struct ContentView: View {
    @Environment(LibraryController.self) private var library
    @Environment(PlayerEngine.self) private var player
    @State private var deckExpanded = true

    var body: some View {
        @Bindable var library = library

        VStack(spacing: 0) {
            if deckExpanded {
                DeckView(onFold: { withAnimation(.spring(duration: 0.45)) { deckExpanded = false } })
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                DeckStrip(onPullOut: { withAnimation(.spring(duration: 0.45)) { deckExpanded = true } })
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            LibraryRack()
        }
        .frame(minWidth: 1200, minHeight: 780)
        .background(Palette.chassis)
        .ignoresSafeArea()
        .fileImporter(
            isPresented: $library.isPickingFolder,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                Task { await library.addFolders(urls) }
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { library.errorMessage != nil || player.errorMessage != nil },
                set: { if !$0 { library.errorMessage = nil; player.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(library.errorMessage ?? player.errorMessage ?? "")
        }
    }
}
