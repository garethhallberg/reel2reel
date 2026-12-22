import SwiftData
import SwiftUI

@main
struct Reel2ReelApp: App {
    private let container: ModelContainer
    @State private var player = PlayerEngine()
    @State private var library: LibraryController

    init() {
        do {
            container = try AppStores.library()
        } catch {
            fatalError("Couldn't open the library store: \(error)")
        }
        let measurements: ModelContainer
        do {
            measurements = try AppStores.measurements()
        } catch {
            fatalError("Couldn't open the measurement store: \(error)")
        }
        let analyser = CachedAnalyser(cache: MeasurementCache(modelContainer: measurements))
        _library = State(initialValue: LibraryController(container: container, analyser: analyser))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(player)
                .environment(library)
                .task {
                    // Tests launch the app too, and shouldn't ask for a music folder.
                    guard !AppStores.isTesting else { return }
                    await library.restoreFoldersAndRescan()
                }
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
