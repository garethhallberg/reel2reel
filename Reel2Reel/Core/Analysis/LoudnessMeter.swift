import Accelerate

/// Integrated loudness from ITU-R BS.1770: K-weighting, 400 ms blocks overlapping by 75%,
/// an absolute gate at −70 LUFS and a relative gate 10 LU below the ungated mean.
/// Blocks are summed into 0.1 LU bins, so memory doesn't grow with the recording.
struct LoudnessMeter {
    private static let floor = -70.0
    private static let binsPerUnit = 10.0

    private let grid: SampleGrid
    private var filters: [KWeighting]
    private var position = 0
    private var step = 0
    private var stepPower = 0.0
    private var recentSteps: [Double] = []
    private var counts = [Int](repeating: 0, count: 1_000)
    private var powers = [Double](repeating: 0, count: 1_000)
    private(set) var blocks = 0

    init(rate: Double, channels: Int) {
        grid = SampleGrid(rate: rate, stepsPerSecond: 10)
        filters = (0..<channels).map { _ in KWeighting(rate: rate) }
    }

    mutating func process(_ block: [[Float]], count: Int) {
        for channel in filters.indices { filters[channel].filter(block[channel], count: count) }
        var start = 0
        while start < count {
            let boundary = grid.frame(step + 1) - position
            let end = min(count, boundary)
            for filter in filters { stepPower += filter.sumOfSquares(start..<end) }
            if end == boundary { finishStep() }
            start = end
        }
        position += count
    }

    private mutating func finishStep() {
        step += 1
        recentSteps.append(stepPower)
        stepPower = 0
        if recentSteps.count > 4 { recentSteps.removeFirst() }
        guard recentSteps.count == 4 else { return }
        blocks += 1
        let power = recentSteps.reduce(0, +) / Double(grid.frame(step) - grid.frame(step - 4))
        let level = Self.loudness(power)
        guard level > Self.floor else { return }
        let bin = min(counts.count - 1, Int((level - Self.floor) * Self.binsPerUnit))
        counts[bin] += 1
        powers[bin] += power
    }

    /// `nil` when nothing rises above the absolute gate.
    var integrated: Double? {
        let count = counts.reduce(0, +)
        guard count > 0 else { return nil }
        let gate = powers.reduce(0, +) / Double(count) / 10
        var kept = 0
        var total = 0.0
        for bin in counts.indices where counts[bin] > 0 && powers[bin] / Double(counts[bin]) > gate {
            kept += counts[bin]
            total += powers[bin]
        }
        return kept > 0 ? Self.loudness(total / Double(kept)) : nil
    }

    private static func loudness(_ power: Double) -> Double { -0.691 + decibels(power: power) }
}

/// The two BS.1770 filter stages for one channel, recalculated for the recording's own rate
/// from the analogue prototypes behind the published 48 kHz coefficients.
private final class KWeighting {
    private let setup: vDSP_biquad_SetupD
    private var delays = [Double](repeating: 0, count: 6)
    private var input: [Double] = []
    private var output: [Double] = []

    init(rate: Double) {
        var k = tan(.pi * 1681.974450955533 / rate)
        var q = 0.7071752369554196
        let high = pow(10, 3.999843853973347 / 20)
        let band = pow(high, 0.4996667741545416)
        var a0 = 1 + k / q + k * k
        let shelf = [(high + band * k / q + k * k) / a0, 2 * (k * k - high) / a0, (high - band * k / q + k * k) / a0,
                     2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
        k = tan(.pi * 38.13547087602444 / rate)
        q = 0.5003270373238773
        a0 = 1 + k / q + k * k
        let highPass = [1, -2, 1, 2 * (k * k - 1) / a0, (1 - k / q + k * k) / a0]
        setup = vDSP_biquad_CreateSetupD(shelf + highPass, 2)!
    }

    deinit { vDSP_biquad_DestroySetupD(setup) }

    func filter(_ samples: [Float], count: Int) {
        if input.count < count {
            input = [Double](repeating: 0, count: count)
            output = input
        }
        vDSP_vspdp(samples, 1, &input, 1, vDSP_Length(count))
        vDSP_biquadD(setup, &delays, input, 1, &output, 1, vDSP_Length(count))
    }

    func sumOfSquares(_ range: Range<Int>) -> Double {
        output.withUnsafeBufferPointer {
            var sum = 0.0
            vDSP_svesqD($0.baseAddress! + range.lowerBound, 1, &sum, vDSP_Length(range.count))
            return sum
        }
    }
}
