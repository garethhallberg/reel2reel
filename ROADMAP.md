# Reel2Reel roadmap

Updated 22 December 2026 · Build 8. Crossfade is complete. All four Smart Reels are available. Audio analysis and adaptive mixing remain open. Local Gemma curation and sleeve design are working prototypes.

## Build 8 listening checks

- [x] Clean track numbers and recognised reversed names in the local library index. Exclude unknown lengths from generation and flag skipped tracks in saved reels.
- [x] Count guest appearances, cap each artist at three on timed sets and aim for three intervening tracks. Apply spacing after Gemma sequences a set.
- [x] Improve contrast for rack search, Smart Reel controls, duration and progress.
- [ ] Audition a fresh Tom Waits set and a C60 on the full library. Check duration, collaboration spacing and missed name variants.

Make it easy to rediscover music buried across hundreds of one-track albums, then play the selection as a continuous set. **A reel can take a few minutes to prepare. The Mac must stay usable and the music must keep playing.**

## The listening experience

Open **Smart Reels** on the rack, pick a tape box or describe a set, choose a running time and press **Make Reel**. Carry on listening or working. When the reel is ready, show its track list, count and playing time. Offer **Play**, **Reshuffle** and **Keep This Reel**. Finishing a job never interrupts the current queue.

| Reel | What it should play | First available |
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

- [ ] Analyse likely candidates first. Estimate tempo, energy, perceived loudness and leading or trailing silence. Record confidence and leave uncertain values unknown. Defer key detection until there is a clear use for it.
- [ ] Cache results by file identity, modification date and analysis version. Resume from completed tracks after quitting. Make a full-library pass optional and show its progress separately.
- [ ] Compare **Garage Punk Fast** against a hand-picked sample of stompers and slower psychedelic tracks. Check half-time tempo errors and avoid treating a loud master as automatically energetic.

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
