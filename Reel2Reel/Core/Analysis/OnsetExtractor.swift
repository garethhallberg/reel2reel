import Accelerate

/// Turns one section of audio into onset curves at 100 frames a second.
///
/// Each frame is a windowed FFT of 42 ms, reduced to 24 log-spaced bands from 60 Hz to
/// 10 kHz. Every band spans at least three bins, as single bins jitter in noise. Channels are combined by power, so opposite phases can't cancel.
final class OnsetExtractor {
    static let framesPerSecond = 100.0
    static let minimumRate = 8_000.0
    private static let bandCount = 24
    /// The lowest bands, up to about 400 Hz, where the kick and bass are.
    private static let kickBands = 5

    private let grid: SampleGrid
    private let size: Int
    /// 42 ms at any rate. The rest of the FFT is padded with silence.
    private let length: Int
    private let log2n: vDSP_Length
    private let fft: FFTSetup
    private let hann: [Float]
    private let bandEdges: [Int]
    private let scale: Float

    /// Samples not yet used by a frame, starting at `origin`.
    private var pending: [[Float]]
    private var origin = 0
    private var frame = 0
    /// Band powers, one row per frame. A 20-second section holds 2,000 rows.
    private var bands: [Float] = []

    private var windowed: [Float]
    private var real: [Float]
    private var imaginary: [Float]
    private var spectrum: [Float]

    init(rate: Double, channels: Int) {
        grid = SampleGrid(rate: rate, stepsPerSecond: Self.framesPerSecond)
        log2n = vDSP_Length(log2(rate * 0.042).rounded(.up))
        size = 1 << log2n
        length = min(size, Int((rate * 0.042).rounded()))
        fft = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        hann = vDSP.window(ofType: Float.self, usingSequence: .hanningDenormalized, count: length, isHalfWindow: false)
        scale = 1 / Float(length) / Float(length)

        let half = size / 2
        let top = min(10_000, rate * 0.45)
        var edges: [Int] = []
        for band in 0...Self.bandCount {
            let hz = 60 * pow(top / 60, Double(band) / Double(Self.bandCount))
            let bin = Int((hz * Double(size) / rate).rounded())
            edges.append(min(half, max(bin, edges.last.map { $0 + 3 } ?? 1)))
        }
        bandEdges = edges
        pending = Array(repeating: [], count: channels)
        windowed = [Float](repeating: 0, count: size)
        real = [Float](repeating: 0, count: half)
        imaginary = real
        spectrum = real
    }

    deinit { vDSP_destroy_fftsetup(fft) }

    func process(_ block: [[Float]], count: Int) {
        for channel in pending.indices { pending[channel].append(contentsOf: block[channel][0..<count]) }
        while grid.frame(frame) + length <= origin + pending[0].count {
            analyseFrame(at: grid.frame(frame) - origin)
            frame += 1
        }
        let used = min(pending[0].count, grid.frame(frame) - origin)
        if used > 0 {
            for channel in pending.indices { pending[channel].removeFirst(used) }
            origin += used
        }
    }

    private func analyseFrame(at offset: Int) {
        let half = size / 2
        let row = bands.count
        bands.append(contentsOf: repeatElement(0, count: Self.bandCount))
        for channel in pending.indices {
            pending[channel].withUnsafeBufferPointer {
                vDSP_vmul($0.baseAddress! + offset, 1, hann, 1, &windowed, 1, vDSP_Length(length))
            }
            real.withUnsafeMutableBufferPointer { real in
                imaginary.withUnsafeMutableBufferPointer { imaginary in
                    var split = DSPSplitComplex(realp: real.baseAddress!, imagp: imaginary.baseAddress!)
                    windowed.withUnsafeBytes {
                        vDSP_ctoz($0.bindMemory(to: DSPComplex.self).baseAddress!, 2, &split, 1, vDSP_Length(half))
                    }
                    vDSP_fft_zrip(fft, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                    vDSP_zvmags(&split, 1, &spectrum, 1, vDSP_Length(half))
                }
            }
            spectrum.withUnsafeBufferPointer { spectrum in
                for band in 0..<Self.bandCount where bandEdges[band + 1] > bandEdges[band] {
                    var sum: Float = 0
                    vDSP_sve(spectrum.baseAddress! + bandEdges[band], 1, &sum,
                             vDSP_Length(bandEdges[band + 1] - bandEdges[band]))
                    bands[row + band] += sum * scale
                }
            }
        }
    }

    /// Finishes the section and releases its samples.
    func curves() -> OnsetCurves? {
        pending = pending.map { _ in [] }
        defer { bands = [] }
        guard frame > 2 else { return nil }
        let reference = vDSP.mean(bands)
        guard reference > 0, reference.isFinite else { return nil }

        // Compress relative to this section's own mean power. A change of level cancels out.
        let levels = bands.map { log10(1 + 1_000 * $0 / reference) }
        let amplitudes = bands.map { ($0 / reference).squareRoot() }
        var bandMeans = [Float](repeating: 0, count: Self.bandCount)
        for index in amplitudes.indices { bandMeans[index % Self.bandCount] += amplitudes[index] / Float(frame) }

        var onsets = [Float](repeating: 0, count: frame)
        var accents = onsets
        var kicks = onsets
        // Compare across 20 ms, as neighbouring frames overlap.
        for frame in 2..<frame {
            let now = frame * Self.bandCount
            let before = now - 2 * Self.bandCount
            for band in 0..<Self.bandCount {
                let rise = levels[now + band] - levels[before + band]
                onsets[frame] += rise
                if band < Self.kickBands { kicks[frame] += rise }
                if bandMeans[band] > 1e-6 {
                    accents[frame] += max(0, amplitudes[now + band] - amplitudes[before + band]) / bandMeans[band]
                }
            }
            onsets[frame] = max(0, onsets[frame] / Float(Self.bandCount))
            accents[frame] /= Float(Self.bandCount)
            kicks[frame] = max(0, kicks[frame] / Float(Self.kickBands))
        }
        return OnsetCurves(onsets: onsets, accents: accents, kicks: kicks)
    }
}

/// Rise per frame, averaged across bands. `onsets` is in decades of compressed power and sees
/// quiet hits. Falling bands count against it: a hit lifts most bands together, while hiss lifts
/// some as others drop. `accents` is linear within each band, so it keeps the difference between strong and weak.
/// `kicks` is like `onsets`, for the lowest bands only.
struct OnsetCurves {
    let onsets: [Float]
    let accents: [Float]
    let kicks: [Float]

    var seconds: Double { Double(onsets.count) / OnsetExtractor.framesPerSecond }

    struct Onset {
        let frame: Int
        let strength: Double
    }

    /// Peaks within ±30 ms that stand clear of the surrounding second.
    var peaks: [Onset] {
        let base = Self.movingMean(onsets, radius: 50)
        var found: [Onset] = []
        for frame in onsets.indices {
            let value = onsets[frame]
            let near = max(0, frame - 3)..<min(onsets.count, frame + 4)
            guard value > base[frame] + 0.12, value == onsets[near].max(),
                  frame - (found.last?.frame ?? -10) > 3 else { continue }
            found.append(Onset(frame: frame, strength: Double(value)))
        }
        return found
    }

    static func movingMean(_ values: [Float], radius: Int) -> [Float] {
        var totals: [Double] = [0]
        for value in values { totals.append(totals.last! + Double(value)) }
        return values.indices.map {
            let low = max(0, $0 - radius), high = min(values.count, $0 + radius + 1)
            return Float((totals[high] - totals[low]) / Double(high - low))
        }
    }
}
