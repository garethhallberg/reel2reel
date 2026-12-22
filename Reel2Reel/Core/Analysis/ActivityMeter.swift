import Accelerate

/// Finds quiet edges and the parts of a recording that contain music.
///
/// Works in 20 ms windows on the loudest channel, ignoring any constant offset. A window is
/// active above −55 dBFS RMS. Music starts and ends at a run of at least 100 ms of active
/// windows, and an edge under 200 ms counts as none.
struct ActivityMeter {
    static let windowsPerSecond = 50.0
    private static let threshold = pow(10, -55.0 / 10)
    private static let sustained = 5
    private static let minimumQuiet = 0.2
    /// Gaps up to a second belong to the music. Dry percussion is mostly gaps.
    private static let bridgedGap = 50

    private let grid: SampleGrid
    private var position = 0
    private var window = 0
    private var sums: [Double]
    private var squares: [Double]

    private var run = 0
    private var firstActive: Int?
    private var lastActive = 0
    private var firstSustained: Int?
    private var lastSustained = 0
    /// The loudest quiet-side window before the music starts, and since it last stopped.
    private var leadingPeak = 0.0
    private var trailingPeak = 0.0
    private var runPeak = 0.0

    private var peak = 0.0
    private var activePower = 0.0
    private var activeWindows = 0
    /// Powers either side of an edge, for spotting fades. One second each.
    private var opening: [Double] = []
    private var openingFrom: Int?
    private var closing: [Double] = []
    private var closingBeforeQuiet: [Double] = []
    private(set) var map = ActivityMap()

    init(rate: Double, channels: Int) {
        grid = SampleGrid(rate: rate, stepsPerSecond: Self.windowsPerSecond)
        sums = [Double](repeating: 0, count: channels)
        squares = sums
    }

    mutating func process(_ block: [[Float]], count: Int) {
        var start = 0
        while start < count {
            let boundary = grid.frame(window + 1) - position
            let end = min(count, boundary)
            for channel in sums.indices {
                block[channel].withUnsafeBufferPointer {
                    var sum: Float = 0
                    var square: Float = 0
                    vDSP_sve_svesq($0.baseAddress! + start, 1, &sum, &square, vDSP_Length(end - start))
                    sums[channel] += Double(sum)
                    squares[channel] += Double(square)
                }
            }
            if end == boundary { finishWindow(frames: grid.frame(window + 1) - grid.frame(window)) }
            start = end
        }
        position += count
    }

    private mutating func finishWindow(frames: Int) {
        var power = 0.0
        for channel in sums.indices {
            let mean = sums[channel] / Double(frames)
            power = max(power, squares[channel] / Double(frames) - mean * mean)
            sums[channel] = 0
            squares[channel] = 0
        }
        peak = max(peak, power)
        let second = Int(Self.windowsPerSecond)

        if power > Self.threshold {
            if firstActive == nil { firstActive = window }
            if activeWindows > 0 && window - lastActive <= Self.bridgedGap {
                for gap in (lastActive + 1)..<window { map.add(window: gap) }
            }
            map.add(window: window)
            lastActive = window
            activePower += power
            activeWindows += 1
            run += 1
            runPeak = max(runPeak, power)
        } else {
            // A run too short to be music counts as noise.
            let noise = run < Self.sustained ? max(power, runPeak) : power
            if firstSustained == nil { leadingPeak = max(leadingPeak, noise) }
            trailingPeak = max(trailingPeak, noise)
            run = 0
            runPeak = 0
        }

        closing.append(power)
        if closing.count > second { closing.removeFirst() }
        if run >= Self.sustained {
            if firstSustained == nil {
                firstSustained = window - run + 1
                openingFrom = firstSustained
                opening = Array(closing.suffix(run - 1))
            }
            lastSustained = window
            trailingPeak = 0
            closingBeforeQuiet = closing
        }
        if openingFrom != nil && opening.count < second { opening.append(power) }
        window += 1
    }

    /// Set when no window rises above the threshold.
    var quietIssue: MeasurementIssue? {
        guard activeWindows == 0 else { return nil }
        return decibels(power: peak) < -90 ? .silent : .tooQuiet
    }

    /// The music, in seconds. Dry clicks never sustain, so fall back to any active window.
    var span: Range<Double> {
        let first = firstSustained ?? firstActive ?? 0
        let last = firstSustained == nil ? lastActive : lastSustained
        return Double(first) / Self.windowsPerSecond..<Double(last + 1) / Self.windowsPerSecond
    }

    func edges(duration: Double) -> (leading: Reading, trailing: Reading) {
        if let quietIssue { return (.unknown(quietIssue), .unknown(quietIssue)) }
        let faded = firstSustained != nil
        return (
            edge(span.lowerBound, quietPeak: leadingPeak, near: opening, faded: faded),
            edge(duration - span.upperBound, quietPeak: trailingPeak, near: closingBeforeQuiet.reversed(), faded: faded)
        )
    }

    /// `near` runs from the edge into the music.
    private func edge(_ seconds: Double, quietPeak: Double, near: [Double], faded: Bool) -> Reading {
        let quiet = seconds >= Self.minimumQuiet ? seconds : 0
        let average = activePower / Double(max(1, activeWindows))
        // Noise within 10 dB of the threshold, or a stray pop.
        var uncertain = !faded || (quiet > 0 && quietPeak > Self.threshold / 10)
        if near.count >= Self.sustained {
            let powers = stride(from: 0, through: near.count - Self.sustained, by: Self.sustained).map {
                near[$0..<$0 + Self.sustained].reduce(0, +) / Double(Self.sustained)
            }
            // The first 100 ms sits 12 dB under the first second, or 30 dB under the whole recording.
            if powers[0] < powers.max()! / 16 || powers[0] < average / 1000 { uncertain = true }
        }
        return Reading(quiet, confidence: uncertain ? 0.4 : 1, issue: uncertain ? .uncertainEdge : nil)
    }
}

/// Which parts of the recording are active, in at most 1,024 bins. Bins double in length as needed.
struct ActivityMap {
    private static let limit = 1_024
    private var bins: [Int] = []
    private var windowsPerBin = 1
    private(set) var activeWindows = 0

    mutating func add(window: Int) {
        while window / windowsPerBin >= Self.limit {
            bins = stride(from: 0, to: bins.count, by: 2).map { bins[$0] + ($0 + 1 < bins.count ? bins[$0 + 1] : 0) }
            windowsPerBin *= 2
        }
        let bin = window / windowsPerBin
        while bins.count <= bin { bins.append(0) }
        bins[bin] += 1
        activeWindows += 1
    }

    var activeSeconds: Double { Double(activeWindows) / ActivityMeter.windowsPerSecond }

    /// Fraction of a stretch that is active, 0–1.
    func activity(from start: Double, seconds: Double) -> Double {
        let width = Double(windowsPerBin) / ActivityMeter.windowsPerSecond
        let first = max(0, Int(start / width))
        let last = min(bins.count, Int(((start + seconds) / width).rounded(.up)))
        guard first < last else { return 0 }
        let active = bins[first..<last].reduce(0, +)
        return min(1, Double(active) / ActivityMeter.windowsPerSecond / seconds)
    }
}
