import SwiftUI

/// Menu bar commands. Space is left alone so typing in the search slot never toggles playback.
struct PlaybackCommands: Commands {
    let player: PlayerEngine
    let library: LibraryController

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Add Music Folder…") { library.isPickingFolder = true }
                .keyboardShortcut("o")
            Button("Rescan Library") { Task { await library.rescan() } }
                .keyboardShortcut("r")
        }
        CommandMenu("Playback") {
            Button("Play / Pause") { player.togglePlayPause() }
                .keyboardShortcut("p")
            Button("Stop") { player.stop() }
                .keyboardShortcut(".")
            Divider()
            Button("Next Track") { player.next() }
                .keyboardShortcut(.rightArrow)
            Button("Previous Track") { player.previous() }
                .keyboardShortcut(.leftArrow)
        }
    }
}
