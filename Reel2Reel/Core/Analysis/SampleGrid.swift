import Accelerate

/// Splits a recording into equal time steps. Boundaries are rounded from the start each
/// time, so rates like 22,050 Hz don't drift.
struct SampleGrid {
    let rate: Double
    let stepsPerSecond: Double

    func frame(_ step: Int) -> Int { Int((Double(step) * rate / stepsPerSecond).rounded()) }
}

/// 10·log₁₀, with a floor that keeps silence finite.
func decibels(power: Double) -> Double { 10 * log10(max(power, 1e-20)) }

/// 0 at or below `low`, 1 at or above `high`.
func ramp(_ value: Double, _ low: Double, _ high: Double) -> Double {
    min(1, max(0, (value - low) / (high - low)))
}

func median(_ values: [Double]) -> Double {
    guard !values.isEmpty else { return 0 }
    let sorted = values.sorted()
    let middle = sorted.count / 2
    return sorted.count.isMultiple(of: 2) ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
}
