# Reel2Reel roadmap

Updated 22 December 2026 · Build 8. Crossfade is complete. All four Smart Reels are available. Audio analysis and adaptive mixing remain open. Local Gemma curation and sleeve design are working prototypes.

**Next up** — [Background audio analysis specification and implementation handoff](#3-listen-to-the-recordings).

## Build 8 listening checks

- [x] Clean track numbers and recognised reversed names in the local library index. Exclude unknown lengths from generation and flag skipped tracks in saved reels.
- [x] Count guest appearances, cap each artist at three on timed sets and aim for three intervening tracks. Apply spacing after Gemma sequences a set.
- [x] Improve contrast for rack search, Smart Reel controls, duration and progress.
- [ ] Audition a fresh Tom Waits set and a C60 on the full library. Check duration, collaboration spacing and missed name variants.

Make it easy to rediscover music buried across hundreds of one-track albums, then play the selection as a continuous set. **A reel can take a few minutes to prepare. The Mac must stay usable and the music must keep playing.**

## The listening experience

Open **Reels** on the rack, pick a tape box or describe a set, choose a running time and press **Make Reel**. Carry on listening or working. When the reel is ready, show its track list, count and playing time. Offer **Play**, **Reshuffle** and **Keep This Reel**. Finishing a job never interrupts the current queue.

| Reel | What it should play | Roadmap milestone |
| --- | --- | --- |
| The Forgotten 45s | Tracks from albums represented by just one song in this library, with optional genre and decade filters | 2 |
| Friday Night Garage | A varied set of 1960s garage punk, spreading artists out across the set | 2 |
| C60 | About an hour of music, keeping songs whole | 2 |
| Garage Punk Fast | The faster, more energetic garage tracks, based on the recordings | 3 |
| Tom Waits & Friends | Tom Waits interspersed with related artists from the collection, with an editable list of suggestions | 5 |

## Identifying builds

- [ ] Show the version, build number and Debug or Release label in **About Reel2Reel** so it’s easy to tell which copy is running. Increment the build number for each build shared for testing or installed in Applications, and update the version number for each release.

## Milestones

### 1. Mix between tracks

- [x] Add a silver **CROSSFADE** dial beside the volume control. Start at OFF and allow up to 15 seconds. Remember the setting.
- [x] Prototype two playback sources feeding a shared output. Cue the next track early, use equal-power fades, leave headroom for overlap and meter the combined sound.
- [x] Switch the label, reels, counter and scrubber together at the midpoint. Seeking during a mix keeps the displayed track and cancels the other source. Pause and resume both together.
- [x] Test OFF, short tracks, skipped or missing files, mixed sample rates, manual transport commands and the end of a reel. Listen for clicks, clipping, gaps and double advances.

### 2. Make the first Smart Reels from existing tags

- [x] Start with **The Forgotten 45s**. Reuse the Albums shelf grouping by album title and shelf artist. Count across the entire library before filtering so a single matching song from a full album never qualifies by accident.
- [x] Add Friday Night Garage with genre aliases, era clues and artist rotation.
- [x] Add C60. Use the existing genre, year, artist and duration fields. Allow genre aliases and show how many tracks lack useful tags. Offer to widen sparse searches.
- [x] Save the recipe separately from the result. Avoid repeated tracks, space artists apart where possible and show the actual running time. Reshuffle makes a fresh selection. Keep copies the exact running order into an ordinary editable reel.
- [ ] Verify a saved reel survives a rescan, reshuffle and relaunch. Test compilations, identical album titles by different artists and a library too small to fill the requested time.

This milestone can ship independently of mixing. It also establishes the background job system below.

### 3. Listen to the recordings

**Status on 22 December 2026 — steps 1 and 2 are built and their automated checks pass. Step 3 is next.** Step 1 stays unchecked until its results are compared by ear. The listener agreed to go on without that for now. Right-click a track and choose **Analyse Track** to see its readings. Reels don't use them yet. See the [step 1](#step-1-handoff) and [step 2](#step-2-handoff) handoffs. This section is the handoff for the next contributor. The original reference checkout is Build 8, commit `12e8c70`. The app is now build 11. Read this section and the [release checks](#background-work-and-release-checks) before editing. Preserve any newer work in the checkout. No previous chat is needed.

#### What the listener should get

Pick **Reels → Garage Punk Fast**, choose a time limit and press **Make Reel**. The app finds plausible garage records from the collection, listens to those it has yet to measure and returns a varied set of fast, energetic songs. A slow psychedelic cut and a stomper with identical tags should receive different scores. A louder remaster should not win merely because it is loud.

**Requirements from the listener**

- A few minutes for a reel is acceptable. The Mac must remain usable. Playing music, scrubbing, crossfading, browsing and working in other apps take priority. Background work must be controllable.
- Use the listener's own recordings locally. Never change files, tags, saved running orders or the playing queue. Never upload recordings, audio features or paths. Analysis works with Ollama stopped, without a model download, network connection or subscription.
- Keep the deck familiar. Preserve the existing four Smart Reels, saved recipes, covers, notes, folder permissions and transport. **Friday Night Garage** remains the quick tag-based choice.

**Proposed first-release defaults** include the controls, units, thresholds, scheduling policy and test budgets below. These are engineering starting points, not measured results or promises about this Mac. Adjust them on the basis of recorded tests and update this section with the evidence. The reference machine is a 16 GB Mac with roughly 3,381 tracks. The decision to prioritise uninterrupted playback over throughput stands.

**Out of scope** for this milestone are changing audio on playback, trimming files, automatic gain, beat matching, pitch changes, key detection, embeddings, new models, a daemon running after quit and a general-purpose DJ editor. Milestone 4 can consume these measurements later. No need to change the working crossfade to ship milestone 3.

#### Build in independently testable steps

1. [ ] **One track offline.** Implement a bounded decoder and pure measurements behind a testable interface. Compare synthetic fixtures and a small listening sample. No automatic library job. *Built. The listening comparison is outstanding.*
2. [x] **Cache and recovery.** Prove a fresh Build 8 library copy can open, save measurements and reopen without losing tracks, entries, notes, sleeves, recipes or bookmarks. Validate invalidation, interruption and offline drives.
3. [ ] **Background controller and controls.** Add a single worker, progress, pause, cancel, retry and resume. Exercise competing playback, rescan and Gemma jobs before enabling large runs.
4. [ ] **Garage Punk Fast.** Use the existing filters, queue only needed files, rank the measured candidates, apply artist and duration rules, and support preview, reshuffle, keeping and saving the recipe.
5. [ ] **Optional whole-library analysis.** Ship only after the resource and playback tests pass. Record actual performance, limitations and the tested Release build here.

The first useful development session ends with step 1 and reproducible test output. A new contributor can pick up the first unchecked step. Keep the checkboxes open until verified. Record the commit, tests, decisions and next step at each handoff.

**Suggested first task for a new coding session**

> Read ROADMAP.md milestone 3 and check git status. Implement only the first unchecked step. Start with an independent analysis decoder and generated audio tests. Keep playback, user files and existing libraries untouched. Report the checks you ran, remaining uncertainties and next step in this document. Do not install the app or start a library-wide job.

Use [the project build instructions](README.md#build-and-run). From the repository root, the full verification commands are

```sh
xcodebuild -project Reel2Reel.xcodeproj -scheme Reel2Reel -destination 'platform=macOS' test
xcodebuild -project Reel2Reel.xcodeproj -scheme Reel2Reel -configuration Release -destination 'platform=macOS' build
```

Check the actual test summary. A test host that times out before connecting has not run the tests. Retry and report the outcome separately from compilation. The install script replaces the installed copy and is unnecessary for building.

#### Where the work belongs

All paths below are relative to [Reel2Reel](Reel2Reel/). This is a native macOS SwiftUI app using Swift 6, SwiftData and SFBAudioEngine. Follow the existing code style and strict concurrency settings.

| Existing code | Integration point |
| --- | --- |
| [App/Reel2ReelApp.swift](Reel2Reel/App/Reel2ReelApp.swift) | Own one app-wide analysis controller and inject it into all windows. Register any new persisted types. Keep decoding out of view bodies and the main actor. |
| [Core/Library/LibraryController.swift](Reel2Reel/Core/Library/LibraryController.swift), [FileScanner.swift](Reel2Reel/Core/Library/FileScanner.swift), [LibraryIndexer.swift](Reel2Reel/Core/Library/LibraryIndexer.swift) | Reuse restored folder access. Coordinate with the automatic launch scan. The indexer batches writes. The current scanner returns a flat list and the indexer deletes unseen paths. Distinguish failed or partial enumeration from a successful empty scan before pruning. |
| [Core/Models/Track.swift](Reel2Reel/Core/Models/Track.swift) | Current identity is a unique path with a modification date. Add independent analysis metadata. Keep the existing positive-duration eligibility rule. |
| [Core/Playback/MixStream.swift](Reel2Reel/Core/Playback/MixStream.swift), [PlayerEngine.swift](Reel2Reel/Core/Playback/PlayerEngine.swift) | Reference the existing decoder and format conversion. Use separate instances. The current mixer produces 48 kHz stereo in blocks up to 2,048 frames and queues up to ten buffers. The mixer tap contains the combined playback signal and is unsuitable for per-file analysis. |
| [Features/Library/LibraryRack.swift](Reel2Reel/Features/Library/LibraryRack.swift) | Compact analysis status and access to a detail sheet. Scans currently cancel active drafts. Coordinate cancellation so an interrupted request cannot replace a newer draft. |
| [Features/Playlists/SmartReel.swift](Reel2Reel/Features/Playlists/SmartReel.swift), [Garage.swift](Reel2Reel/Features/Playlists/Garage.swift), [ReelOrder.swift](Reel2Reel/Features/Playlists/ReelOrder.swift) | Extend SmartKind and ReelRecipe, reuse Garage.matches, then feed ranked candidates to ReelOrder. Keep analysis lifetime separate from SmartDraft and its view. |
| [RecipeBook.swift](Reel2Reel/Features/Playlists/RecipeBook.swift), [Ollama.swift](Reel2Reel/Features/Playlists/Ollama.swift) | Preserve decoding of the existing smartReelRecipes.v1 array. New settings must be optional or explicitly defaulted on decode. Coordinate all inference requests, including sleeve generation, with the analysis worker. |
| [Reel2ReelTests](Reel2ReelTests/) | Add Swift Testing suites. Use generated audio, fake scheduling signals and disposable stores. No dependency on a personal catalogue, output device or Gemma for measurement tests. |

Suggested new files under `Core/Analysis/` separate a streaming file reader, numerical measurements, cache access and job scheduling. Pass plain Sendable snapshots and identifiers between actors. Reuse existing dependencies first. Document any new dependency, licence, sandbox implications, package size and reason before adopting it.

#### Controls and behaviour

- **First launch after upgrade** does the normal metadata scan. Do not analyse the whole collection or block launch. Show **Analyse Library** in a small analysis panel accessible from the rack. Display current coverage, for example “412 of 3,381 measured · 3 unavailable”. Explain that the first pass can take time.
- **Make Reel** first filters using cached library tags, counts valid measurements and queues only missing or stale candidates. Show “Checking tags”, “Analysing 12 of 84 · 29 already measured”, “Choosing tracks” and “Ready”. Use legible amber on dark glass. Use an indeterminate indicator only before the total is known. Keep the status visible when leaving Reels or folding the deck.
- **Pause** stops new reads at a safe block boundary and releases the decoder. **Resume** restarts the interrupted track and skips completed ones. **Cancel** removes that request, keeps completed results, dismisses its progress and leaves the previous preview and queue intact. An explicit pause stays paused across relaunch. An automatic pause explains why and resumes only when safe.
- **Use measured tracks** offers an early preview once eligible results exist. If chosen, release the remaining demand for that reel. A separately requested full-library pass may continue. Never silently broaden the genre, time period or energy criteria to fill a set.
- **Analyse Library** is opt-in, deduplicates queued work and has a separate total and controls. **Retry Failed** rechecks accessible failures. **Clear Analysis** confirms first, cancels analysis and discards only derived measurements and analysis jobs. No tag changes, rescans, playlist deletions or changes to user files.
- **Inspect a track** via a track context menu or detail view. Show BPM and confidence, energy out of 100, integrated loudness in LUFS, leading and trailing quiet time, analysis state and any failure reason. Show “Unknown” for unavailable measurements. Offer **Analyse** or **Reanalyse** for one track.
- **Completion** updates the rack and makes the new preview available. No autoplay, focus stealing or automatic saving. Keep **Play**, **Reshuffle**, **Keep This Reel** and **Recipes** consistent with Build 8. Reshuffling unchanged candidates needs no decoder or model calls. A saved reel is a snapshot, even after reanalysis.

**Example of progress and recovery.** Of 100 candidates, 60 are already current. After 10 successful new reads and two failures, show 72 of 100 processed, 70 measured, two failed and 28 remaining. Pausing during the next file must not increment the count. After a restart with unchanged files, reuse those 70 measurements. Keep the two failures visible without retrying them on every launch. A later retry must replace the prior outcome, never double-count it.

#### Worker, priorities and interruption

- One shared utility-priority worker, one file at a time, one queue entry per file revision. Keep a set of requesting jobs for each entry. Honour manual track requests first, active reel requests second and whole-library work last. Use FIFO within each class. Promote an existing request instead of decoding it twice. Cancelling one requester must not cancel another's work.
- Run decoding, file access, DSP and cache fetches off the main actor and outside audio callbacks. The UI receives bounded updates, at most four per second plus state changes. No new task per sample, block or library item. Use bounded input and scratch buffers. Keep only running statistics, limited feature windows and lightweight queue metadata. Do not retain a song's PCM or a full-library waveform.
- Playback always wins. Allow one throttled worker while playback is healthy. Yield during start, seek and crossfade if necessary. Measure queued **audio time** including partial buffers. Proposed guard for normal playback is to pause if queued audio falls below 120 ms, resume after at least 250 ms for five seconds, and ignore natural end-of-queue drain. A detected underrun suspends analysis until playback stops or the listener retries. Do not put logging or analysis locks on the render thread.
- Let a library scan or a local model request pause analysis. Release the decoder before starting inference. Prevent a long background pass from blocking **Ask Gemma** or **Make Sleeve**. Never suspend playback to run analysis. When the scan ends, revalidate jobs against the current catalogue. Preserve existing progress for unchanged files.
- Back off on sustained load. Pause on serious or critical thermal state, memory pressure, or system sleep. Resume once conditions are healthy for 30 seconds and folder access has been restored. A user pause overrides automatic resume. Use cancellation checks between read blocks and before every commit or UI update. Give jobs generation IDs to reject stale responses after cancellation, replacement or clearing.
- Persist the requested scope, settings, state and completed results. After relaunch, wait for folder restoration and scan completion. Resume an explicitly started running library pass. Offer to resume an interrupted reel request. Do not revive cancelled jobs. Never make quitting wait for a file to finish. A crash may require repeating the unfinished track.

#### Measurement contract for version 1

Read original audio from the authorised file with an independent SFBAudioEngine decoder. Track time in decoded frames and the actual sample rate. Support the same local formats as playback where decodable, including MP3, WAV, Ogg Vorbis, Opus, FLAC, M4A and AIFF. Handle differing sample rates and mono/stereo. Convert to float PCM consistently. Keep channel information for loudness and silence. Avoid phase cancellation when combining onset features. Report unsupported layouts honestly. Measurements must be independent of output volume, device, playback position and crossfade.

| Field | Definition and proposed initial method |
| --- | --- |
| Duration | Decoded frames divided by sample rate, in seconds. Use it to validate results. Flag materially inconsistent metadata for investigation. No silent rewrite of source tags. |
| Tempo | BPM as a floating-point estimate plus confidence from 0 to 1. Use a short-time onset envelope and periodicity analysis over several separate active sections. Suggested starting point is 20-second windows, 10 ms hop and a 60–220 BPM search. Compare half/double candidates, rhythmic peak strength and agreement across sections. Require at least two credible sections for high confidence. Ambiguous pulses or insufficient material yield low confidence or unknown. |
| Energy | Relative intensity, 0–100, independent of the volume knob. On active windows use level-normalised onset density, onset strength and rhythmic activity. Start with weights 45%, 35% and 20%. Scale each component to 0–1 using documented fixed calibration ranges from fixtures and listening tests, clamp and use the median across windows. Freeze and version calibration before release. Avoid using raw RMS, loudness or BPM alone. Store separate energy confidence based on signal quality and usable coverage. |
| Loudness | Integrated LUFS over the whole decoded programme, retaining channels and applying weighting and gating according to [ITU-R BS.1770-5](https://www.itu.int/rec/R-REC-BS.1770-5-202311-I/en). Use a validated implementation or verify against independent reference measurements. Keep only bounded summaries for gating. Silence or material below the gate yields unknown. Never label plain RMS as LUFS. |
| Quiet edges | Leading and trailing quiet seconds measured independently in 20 ms windows. Start with a conservative threshold of −55 dBFS on the loudest channel, a 200 ms minimum quiet run and a 100 ms sustained onset/release test. Record zero for a clearly active edge. Mark uncertain noisy or fading boundaries as low confidence. Do not count internal pauses or trim the actual audio. |
| Quality | Numeric results must be finite and in range. Store a reason for unknown values, e.g. silent audio, too short, unstable pulse or unsupported channels. An all-silent track must not acquire a tempo or count the same time as both lead and tail. Known loudness with uncertain tempo is a valid partial result. |

**Detector starting point.** For a reproducible first experiment use non-overlapping active windows from the beginning, middle and end, up to 20 seconds each. For shorter songs divide the usable span into two or three windows of at least eight seconds where possible. With less than 16 seconds of active signal, keep tempo uncertain. Loudness and edge analysis still run. For energy calibration, derive fixed lower and upper bounds from the 10th and 90th percentiles of each feature on the calibration subset only. Store those constants with the version and never renormalise against the current user's library or a particular reel. Skip an uninformative feature if its bounds coincide and renormalise the remaining weights. Document onset detection, peak ambiguity and confidence calculations alongside the fixtures. Confidence is an internal reliability score, not a calibrated probability.

Use a full streaming pass for loudness and edges. Sample bounded windows throughout the recording for rhythm, including the middle. Do not infer whole-track loudness or an ending from an opening excerpt. Pick representative windows by duration where available and retain bounded summaries when length is unknown. Include sample rate conversion, downmix, detector parameters, confidence mapping and calibration in the analysis version. No feature is read from Gemma or estimated from a genre tag.

#### Storage and failure handling

- Suggested persistence is a separate SwiftData analysis entity with a unique track key. Store the path-based track identity, observed modification time and byte size, analysis version, measured date, decoded duration, optional measurements and confidences, quality flags, state, last failure and retry count. Store completed results independently of any one request. Keep the cache disposable. Do not duplicate the audio, raw samples or security-scoped bookmark.
- A cache hit requires a valid matching identity, file revision and analysis version. Compare actual size and modification time before and after decoding. Do not rely on the indexer's one-second tolerance alone. If the revision changes mid-read, discard it and queue the new revision once. Handle missing timestamps conservatively. A rename can be treated as a new path. A version bump lazily invalidates old results. Never silently use a stale score.
- Save each completed track atomically on a background context. Never publish an incomplete result. A valid partial measurement with unknown fields is a completed record and should not retry endlessly. On write failure pause the job, explain the problem and offer retry. Never reset the music library to recover the analysis cache.
- When a disk disconnects or access expires, mark affected work unavailable, retain previous results and continue other roots. Offer reconnect or reauthorise. Retry when access returns. Only a confirmed successful enumeration can establish that a track has been deleted. Do not let an unreachable root erase tracks, playlist entries or artwork.
- Corrupt, unsupported or unreadable files must not abort a batch. Count and list failures with a human-readable reason. Retry a transient read once per run. Skip permanent errors until the file changes, the algorithm changes or the user explicitly retries. Progress must reach a terminal state even with failures. Track completed, cached, failed and unavailable counts separately.

#### First consumer — Garage Punk Fast

1. Reuse **Friday Night Garage** artist, album and genre matching, including configurable aliases and the default 1960s era. Default to 45 minutes and support the existing lengths. Exclude missing files and tracks without a positive finite duration. Deduplicate before expensive work where identity is certain.
2. Analyse matching tracks only, prioritising those with explicit garage tags. Reuse current cache hits. If no candidates exist, offer **Try all decades** or edit the aliases. If the library is still scanning, show a waiting state.
3. Expose minimum BPM and energy in the Garage Punk Fast settings. Start with a minimum 140 BPM, energy 60/100 and confidence of at least 0.65 on both measurements. Reject uncertain half-time or double-time interpretations. Rank eligible songs by 60% energy divided by 100 plus 40% tempo scaled from the chosen minimum to 200 BPM and clamped to 0–1. Shuffle close scores within five percentage points for variety. Offer minimum BPM from 80 to 180 in steps of five and minimum energy from 0 to 100 in steps of five. Lowering energy never admits an unknown value. These defaults must be tuned against the listening sample before release.
4. Keep **ReelOrder** duration, artist alias, guest-credit, duplicate and spacing rules. Use whole songs and show the pre-crossfade duration as in Build 8. Keep a strong first pick and favour variety among close matches. Verify that the variety pass cannot admit ineligible songs.
5. Show coverage and exclusions, for example “62 checked · 21 fast · 9 uncertain”. Show BPM and energy on preview rows. If the set runs short, explain the shortfall and offer to lower thresholds, widen the era or use the regular Friday Night Garage. Require an explicit choice. Do not mislabel an unmeasured set as fast.
6. Save the filters and thresholds in the reusable recipe. Re-evaluate against the current library on reload. Preserve the old recipe format and test a mixed list of all five reel types. Existing Artist & Friends, C60, The Forgotten 45s and Friday Night Garage must still work with an empty analysis cache.

#### Definition of done and evidence to leave in this file

- [ ] **Numerical tests.** Generate click tracks at 80, 120, 160 and 190 BPM at 44.1 and 48 kHz in mono and stereo. Require estimates within ±2 BPM on clean unambiguous pulses. Include syncopation, half/double ambiguity, drift, silence, anti-phase stereo, a short clip and a fade. Fail a confident octave error. On known digital quiet edges target ±0.1 s. Compare integrated loudness within ±0.5 LU of reference files. A clean copy attenuated by 6 dB should lose about 6 LU while changing energy by at most five points.
- [ ] **Lifecycle tests.** Cover fresh, cached, modified, renamed, deleted, corrupt, inaccessible and replaced-during-read files. Exercise concurrent request deduplication, cache version change, forced retry, failed save, pause, cancel, sleep, quit, restart, scan and clear. Confirm zero new decodes for a warm unchanged selection. No cancelled result may replace a newer preview.
- [ ] **Compatibility tests.** Open a disposable copy of a Build 8 store and recipe preferences, rescan, reopen and compare tracks, order, sleeves, notes and recipe settings. Simulate a removed drive and a partially enumerated directory. Include a completely empty library. Never run destructive tests on the listener's live store.
- [ ] **Musical tests.** Before tuning, label at least 20 representative garage tracks by ear, including fast stompers, slow psychedelic tracks, loud remasters, quiet singles and noisy transfers. Reserve half as a holdout. Record false positives, false negatives, unknowns and half-time mistakes. Proposed target is at least 80% of selected holdout tracks judged fast, with at least half the known fast examples retrieved. Report counts alongside percentages. Compare Friday Night Garage and Garage Punk Fast with the same filters.
- [ ] **Responsiveness tests.** Compare idle playback with a cold reel, a warm reel and optional full-library analysis in a signed Release app. Run at least 15 minutes with playback, crossfades, search, folding, rapid scrubs, skips and a Gemma request. Require zero analysis-induced dropouts or UI hangs. Initial targets are under 100 ms for normal UI responses, pause/cancel acknowledged within one second, under 150 MB incremental resident memory for analysis and no growth proportional to decoded song length. Record CPU, memory pressure, thermal state, buffer starvation, tracks/minute and time to first usable reel. If playback degrades, back off before chasing speed.
- [ ] **Release handoff.** Run the full test scheme, build and verify a signed Release app, increment the build number and check the visible version. Record the build, commit, Mac, test set size, baseline and measured results, remaining defects and next action. Keep the installed copy unchanged unless asked to replace it.

| Evidence | Build / commit | Result | Next action |
| --- | --- | --- | --- |
| Planning baseline | 8 / `12e8c70` | No audio analysis implemented or benchmarked | Start step 1 with generated fixtures and one local test file |
| Step 1, offline analysis | 10 / uncommitted, on top of `c0ac535` | Full test scheme (134 passes) and Release build pass. 32 local tracks measured. Loudness within 0.06 LU of ffmpeg | Compare the tracks below by ear, then start step 2 |
| Step 2, cache and recovery | 11 / uncommitted, on top of `a4a1667` | Full test scheme and Release build pass. Build 8 library and a copy of the real one open unchanged | Start step 3 |

#### Step 2 handoff

**Decisions**

- Measurements live in their own store, `Analysis.store`, beside the library's `default.store`. The library's tables are exactly those of Build 8, so there is no migration. A damaged measurement store is deleted and recreated. If that fails, results are kept in memory for that launch.
- `CachedAnalyser` is the way in. It returns a saved result only if the path, exact modification date, byte size and analysis version all match. `MeasurementCache` is the background actor that reads and writes the store.
- The file is checked before and after each read. If it changed, it is measured once more. If it changes again, nothing is saved. Cancelled work is never saved.
- A read error is tried twice. A damaged file is then remembered until it changes, the analyser changes or the listener presses **Measure Again**. An unreachable file is reported as unavailable, never as damaged, and keeps its saved result.
- If a result can't be saved, the panel still shows it and says so.
- **Library fix.** A rescan with a drive missing used to delete its tracks and take them off reels. The scan now keeps tracks in any folder it couldn't read.
- Tests launch the app with an empty in-memory library, so they no longer open or rescan the listener's own.

**Checked.** Tests are in [MeasurementCacheTests.swift](Reel2ReelTests/MeasurementCacheTests.swift). A 500-track library made by Build 8's models (`12e8c70`) opened with every field identical, was edited, then opened in Build 8 again. A disposable copy of the real library matched too: 3,382 tracks, 5 reels, 63 entries, 1 sleeve and 1 folder. Recipes are in preferences, which this step doesn't touch.

**Left for step 3**

- Two requests for the same track at once are both measured. Share the work when the queue is added.
- Pause, sleep, clearing the cache, and removing results for deleted tracks.
- Not checked by hand: the panel, and unplugging a real drive. An unplugged drive was simulated by moving its folder.
- A drive that leaves behind an empty but readable folder still looks like deleted files.

#### Step 1 handoff

The code is in `Core/Analysis/`. `TrackAnalyser.measure(url)` is synchronous, checks for cancellation between blocks and returns a Sendable `TrackMeasurements`. Tests are in [AnalysisTests.swift](Reel2ReelTests/AnalysisTests.swift) and use only generated audio. No new dependency, persistence or library job. Playback code is unchanged.

**Try it in the app.** Right-click a track in Tracks, Artists, Albums or a reel and choose **Analyse Track**. The panel (`AnalysisSheet`, with text from `AnalysisReadout`) measures that one track in the background and cancels when closed. Since step 2 it reuses a saved result. The panel itself has not been checked by hand.

**Decisions**

- Two passes. The first streams the whole file for duration, loudness and quiet edges. The second seeks to up to three 20-second sections of the active span for tempo and energy.
- Onsets are the net rise across 24 bands, in 42 ms windows every 10 ms, relative to the section's own mean power. Counting only rising bands made steady hiss score 75 for energy.
- Tempo uses autocorrelation at up to six beat multiples. Confidence falls when strong and weak hits take turns, when sections disagree by more than 4%, or when fewer than two sections are credible.
- A pulse of 140 BPM or more is checked against the lowest bands. If the kick returns every four pulses but not every two (ratio under 0.7), the pulse is eighth notes and is halved. Between 0.7 and 0.85, confidence falls. If more sections were halved than not, the slower reading wins.
- Energy confidence is the agreement between sections, capped at 0.4 with under 16 seconds of active music.
- Loudness covers mono and stereo. Mono counts as one channel, so it reads 3 LU below the same signal in two. Surround loudness is unknown.
- Dry clicks, pops, fades and hiss near the threshold mark a quiet edge as uncertain (0.4).
- Energy calibration for analysis version 1: density 3.5–5.3 onsets a second, strength 0.28–0.49, activity 0.042–0.065. These are the 10th and 90th percentiles of 32 tracks, four each from eight garage folders. Leave those tracks, starting with the ones below, out of the later holdout.

**Measured** on a 16 GB M1 Pro with a Release build of the analysis code: 0.2–0.8 seconds a track and about 16 MB peak for the process. An hour-long WAV took 1.1 seconds at 14 MB. Cutting four real tracks by 6 dB changed loudness by 6.00 LU and energy by under 0.2. Resampling them from 44.1 to 48 kHz moved energy by up to 2 points.

**Remaining uncertainty**

- No tempo or energy result has been checked by ear. Calibration and confidence rules are provisional. Raise `TrackMeasurements.currentVersion` if they change after results are cached.
- The user found AC/DC's Let Me Put My Love Into You read 196 instead of 98. The kick check above fixed it. On 60 better-known tracks, eight moved to half speed. None of the fast Clash or Ramones tracks did. Reference tempos were from memory, so they check the octave, not the exact figure.
- Still wrong or doubtful after that fix: Ziggy Stardust, Starman and No Sleep Till Brooklyn read double at 0.33 confidence or less. The Guns of Brixton reads 192 at 0.62, and may be 78 or 156. Two Ramones tracks still read half, up to 0.57.
- Four of the 32 calibration tracks moved to half speed and need checking by ear: You Were Telling Lies (95), People Games Play (73), Unchain My Heart (85) and Lively One (88).
- Only 10 of 32 tracks reach 0.65 tempo confidence. With the proposed 140 BPM, energy 60 and 0.65 confidence, **one of 32 passes**. An energy of 50 is typical of garage by construction, so 60 is strict. Tune this before step 4.
- Evenly struck eighth notes can still pass for the beat. Check Not Fade Away first, as 98 BPM may be the truer reading. The kick check didn't change it.

**Listen to these** and tap along. Note the right BPM, whether half or double feels truer, and whether the track is fast.

| Track | BPM | Confidence | Energy |
| --- | --- | --- | --- |
| End – Not Fade Away | 196 | 0.77 | 75 |
| Y'all's – Please Come Back | 184 | 0.68 | 10 |
| Sands – Open Your Eyes | 170 | 0.78 | 63 |
| Dovers – She's Gone | 161 | 1.00 | 24 |
| Zakary Thaks – Bad Girl | 153 | 0.34 | 91 |
| What's Left – Girl Said No | 146 | 1.00 | 80 |
| Satans – Makin' Deals | 145 | 0.90 | 50 |
| Do You Need Me | 126 | 0.98 | 17 |
| Chasers – Hey Little Girl | 111 | 0.00 | 85 |
| The Mint – Were Friends | 74 | 0.40 | 0 |

### 4. Sequence the set and refine the mix

- [ ] Offer steady energy or a gradual build. Balance artist variety against tempo and energy. Estimate listening time using actual track overlaps.
- [ ] Add optional loudness matching and silence-aware transitions. Shorten fades for clean, abrupt endings. Preserve intentional pauses when automatic adjustments are off.
- [ ] Audition a set with quiet intros, noisy vintage singles, hard stops and long fades. Check transitions by ear as well as by meter.

### 5. Describe a reel to Ollama

- [x] Choose artists from the local catalogue, rank available recordings and sequence a timed set with sleeve notes. The three-stage Tom Waits test took 25 seconds with 19 sample artists. Benchmark larger libraries separately.
- [x] Prototype Artist & Friends with local Gemma, editable artist suggestions, manual fallback and library-only track selection. Two warm requests took roughly 8–9 seconds each on the development Mac. Check the signed app during real playback separately.
- [ ] Compare [Juke 1.7B](https://huggingface.co/asharrm/juke-1.7b-dev) against Gemma on the same prompts. Measure how many suggested songs are actually available, musical fit, repeats, latency and memory. For audio similarity, evaluate [MERIT](https://huggingface.co/amaai-lab/merit) separately.

> Give me 90 minutes of dirty 60s garage punk, increasingly frantic, with a bit of early Stones thrown in.

- [ ] Use Ollama already installed on this Mac. Check available local models and benchmark a small one during playback. Verify sandbox access to the local service in a signed Release build. Keep requests on loopback and disable cloud fallback.
- [ ] Ask the model for a structured recipe and related artist suggestions. Send only the prompt and relevant metadata, excluding audio and file paths. Match suggestions against the local catalogue and let the user edit them.
- [ ] Validate the recipe and select actual library tracks in the app. Use measured audio features for tempo and energy. Explain missing artists or a short set. Keep the rule-based generator usable if Ollama is offline, slow or returns invalid output.
- [ ] Try **Tom Waits & Friends** and the garage request above. Check every selection exists, review the musical fit and save good recipes for reuse without another model call.

## Background work and release checks

These checks apply from the first generator onwards.

- [ ] Run selection, analysis and model requests away from the UI and audio threads. Follow the existing library indexer's batched approach. Pass identifiers and plain values between workers and the UI.
- [ ] Start with one heavy job at a time and bounded memory use. Queue further requests. Avoid simultaneous analysis and model inference. Back off under memory or thermal pressure and pause work if playback suffers.
- [ ] Show the current stage, progress where measurable, and **Cancel**. Allow analysis to pause and resume. Cancel outstanding requests, discard late replies and preserve the last completed reel if a job fails.
- [ ] Test on this Mac with a large library while playing, scrubbing, searching, switching apps and cancelling jobs. Record time to result, peak memory, CPU load and any audio dropouts or UI stalls. Tune concurrency and model size before increasing throughput.
- [ ] Check the signed Release app with Ollama unavailable, a music drive disconnected and a rescan in progress. Verify existing reels and playback still work.
