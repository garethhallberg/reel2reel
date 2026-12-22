import Foundation

/// Measurements as text for the analysis panel.
enum AnalysisReadout {
    struct Row: Equatable, Identifiable {
        let label: String
        let value: String
        var confidence: String?
        var note: String?
        var id: String { label }
    }

    static func rows(_ result: TrackMeasurements) -> [Row] {
        [
            row("Tempo", result.tempo) { "\(Int($0.rounded())) BPM" },
            row("Energy", result.energy) { "\(Int($0.rounded())) / 100" },
            // Loudness is either measured or unknown, so a confidence would always read 100%.
            row("Loudness", result.loudness, showsConfidence: false) { String(format: "%.1f LUFS", $0) },
            row("Quiet at start", result.leadingQuiet) { String(format: "%.1f s", $0) },
            row("Quiet at end", result.trailingQuiet) { String(format: "%.1f s", $0) },
            Row(label: "Length", value: result.duration.clockString),
        ]
    }

    /// Problems with the file as a whole, always in the same order.
    static func fileNotes(_ result: TrackMeasurements) -> [String] {
        MeasurementIssue.allCases.filter(result.flags.contains).map(\.explanation)
    }

    private static func row(_ label: String, _ reading: Reading, showsConfidence: Bool = true,
                            format: (Double) -> String) -> Row {
        Row(label: label,
            value: reading.value.map(format) ?? "Unknown",
            confidence: showsConfidence && reading.value != nil ? "\(Int((reading.confidence * 100).rounded()))%" : nil,
            note: reading.issue?.explanation)
    }
}
