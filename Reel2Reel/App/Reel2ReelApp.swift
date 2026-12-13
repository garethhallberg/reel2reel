import SwiftData
import SwiftUI

@main
struct Reel2ReelApp: App {
    private let container: ModelContainer
    @State private var player = PlayerEngine()
    @State private var library: LibraryController

    init() {
        let schema = Schema([Track.self, Playlist.self, PlaylistEntry.self, MusicFolder.self])
        do {
            container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema))
        } catch {
            fatalError("Couldn't open the library store: \(error)")
        }
        _library = State(initialValue: LibraryController(container: container))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(player)
                .environment(library)
                .task { await library.restoreFoldersAndRescan() }
        }
        .modelContainer(container)
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 880)
        .windowResizability(.contentMinSize)
        .commands {
            PlaybackCommands(player: player, library: library)
        }
    }
}
