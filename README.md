# Reel2Reel

A macOS music player for a local library of MP3, WAV and OGG files, styled as a brushed-aluminium studio tape deck.

See the [roadmap](ROADMAP.md) for track mixing, Smart Reels and local generation with Ollama.

## Build and run

1. Open `Reel2Reel.xcodeproj` in Xcode 16 or later.
2. Wait for Swift Package Manager to fetch **SFBAudioEngine** and its dependencies. The first time takes a minute or two.
3. Choose the **Reel2Reel** scheme and **My Mac**, then press ⌘R.
4. On first launch, pick your music folder. The app remembers it with a security-scoped bookmark and rescans it at each launch.

The app is signed to run locally (no team needed). To distribute it, set your team under Signing & Capabilities.

Run the tests with ⌘U. They use Swift Testing.

### Installing in Applications

```sh
./scripts/install.sh
```

This builds a Release copy, replaces `/Applications/Reel2Reel.app` and opens it. Your library, reels and folder access carry over, because every build shares the same bundle ID and sandbox container.

## Using it

- **Double-click** a track to play from there to the end of the list.
- **Right-click** a track → **Add to Reel** to put it on a playlist ("reel").
- **Right-click** a track → **Analyse Track** to measure its tempo, energy, loudness and quiet edges. Results are kept in their own file, `Analysis.store`, apart from your library, and reused until the music file or the analyser changes. **Measure Again** ignores the saved result.
- The rack buttons switch between **Tracks**, **Artists**, **Albums** (tape boxes on a shelf) and **Reels**.
- Search filters the section you're looking at.
- **Click the scale** below the track label to seek while playing or paused. Drag to preview the time and reel position, then release to seek. This works on both decks.
- **Crossfade** — drag the silver dial beside Volume up or down to set OFF (default) or 1–15 seconds. The setting is remembered. When enabled, the player reserves 3 dB of headroom. Each fade is capped at half of either track and a fade already underway finishes at its original length.
- The deck switches to the incoming track halfway through a mix. Pause freezes both tracks. Seeking restarts playback from the displayed track at the selected position and preserves pause.
- **Reels → C60** builds up to an hour of whole tracks, before crossfade overlap. Optionally filter by decade and one or more comma-separated genre terms. **Reshuffle** draws a new selection.
- **Recipes → Save Recipe** inside a Smart Reel saves the filters, length and, for Artist & Friends, the prompt and artist list on this Mac. Select a named recipe from the same menu to rebuild from your current library without calling Gemma. Prompt-only recipes wait for **Ask Gemma**. **Keep This Reel** still saves the exact track order separately.
- Timed Smart Reels limit each credited artist to three appearances, including guest credits, and aim for three intervening tracks where possible. **All tracks** relaxes the cap. Duplicate artist/title pairs and tracks with missing or invalid durations are excluded. Existing saved reels retain those entries marked **Skipped** and omit them from playback and the sleeve track list.
- Scanning cleans numeric track prefixes and recognised reversed artist names in the local index. Music files and their tags are never edited.
- **Reels → The Forgotten 45s** shuffles tracks from albums represented by just one song in your library. Choose a genre, decade and time limit, then press **Make Reel**. **Reshuffle** changes the draft. **Keep This Reel** saves the order as an editable playlist. Times are the sum of whole tracks before crossfades.
- **Reels → Friday Night Garage** starts with a 45-minute set of 1960s garage punk from the entire library. It uses genre and album wording, including Freakbeat and proto-punk, plus a short list of period artists. Explicit 60s labels can override a reissue date. Add comma-separated genre aliases or try all decades for a broader selection. It cycles through artists and skips repeated artist/title pairs. It does not measure tempo or energy.
- **Reels → Artist & Friends** — choose a time limit, describe the set and press **Ask Gemma**. Local Gemma compares artists in your library, ranks their recordings and sequences the set with short sleeve notes. Larger libraries take several rounds. You can cancel and keep listening throughout.
- The app sends up to 600 characters of your prompt, artist names and candidate track tags (title, album, genre and year) to `gemma4:12b-it-qat` at `127.0.0.1:11434`. It never sends audio or paths. Musical fit is inferred from tags and model knowledge. It cannot measure mood or tempo.
- **Keep This Reel** saves the running order. **Reshuffle** uses the artist list locally and replaces the curated sequence. Edit the semicolon-separated artists and press **Make Reel** for a manual selection without Ollama. Press **Ask Gemma** again to curate a different set.
- **Reels → select a saved reel → Make Sleeve → Ask Gemma** sends the reel name, notes and up to 40 artist and title pairs to local Ollama. Gemma supplies a title, notes, pattern and colours. Reel2Reel draws the sleeve. Flip it over to see the running order. Try another design or choose **Keep sleeve** to store it with the reel. Click a saved cover to reopen it.
- **Fold deck** tucks the machine into a slim strip so the library has more room.
- Shortcuts: ⌘P play/pause, ⌘. stop, ⌘← / ⌘→ previous/next, ⌘O add a folder, ⌘R rescan.

## Architecture

SwiftUI with the Observation framework and SwiftData, without a ViewModel for every screen.

- **Views read data directly** with `@Query` and keep only small view-local `@State`.
- **Shared state lives in a few `@Observable` objects in the environment**:
  - `PlayerEngine` (`@MainActor`) schedules short buffers on a shared AVAudioPlayerNode and meters the combined output. The MixStream actor uses SFBAudioEngine decoders, converts to 48 kHz stereo and mixes equal-power transitions off the main thread.
  - `LibraryController` (`@MainActor`) owns the music folders, their bookmarks and the scans.
- **`LibraryIndexer` is a `@ModelActor`.** It walks the folders, reads tags and saves to SwiftData in batches of 200, off the main thread.
- **Pure logic lives in plain types with tests**: `TagNormaliser`, `DeckGeometry` (reel positions and the tape path), `LibraryGrouping`, `Reorder` and the time formatting.
- Swift 6 language mode with strict concurrency. Callbacks from the audio thread are built in `nonisolated` code and hop back to the main actor explicitly.

```
Reel2Reel/
  App/            App entry, menu commands, root view
  Core/
    Models/       Track, Playlist + PlaylistEntry, MusicFolder (SwiftData)
    Library/      FolderAccess, FileScanner, TagReader, LibraryIndexer, LibraryController
    Playback/     PlayerEngine, MixStream
    Analysis/     AudioFileReader, TrackAnalyser and its detectors (offline, not used by the app yet)
  DesignSystem/   ReelView, VUMeter, TapeCounter, LabelTape, VolumeKnob, button styles, materials
  Features/
    Deck/         DeckView, DeckStrip, TapeTransportView, DeckGeometry
    Library/      LibraryRack, Tracks, Artists, Albums
    Playlists/    Reels shelf, reel editor, Add to Reel menu
Reel2ReelTests/   Swift Testing suites
```

Artists and albums are worked out from the tracks rather than stored as separate models. That keeps scans simple and avoids out-of-date duplicates.

### Why SFBAudioEngine

AVFoundation can't play Ogg Vorbis. [SFBAudioEngine](https://github.com/sbooth/SFBAudioEngine) (MIT) plays and reads tags for MP3, WAV, Ogg Vorbis/Opus, FLAC and more behind one API.
