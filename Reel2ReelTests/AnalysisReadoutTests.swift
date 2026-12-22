import Foundation
import Testing
@testable import Reel2Reel

@Suite struct AnalysisReadoutTests {
    private func measurements(tempo: Reading = Reading(145.6, confidence: 0.9),
                              flags: Set<MeasurementIssue> = []) -> TrackMeasurements {
        TrackMeasurements(duration: 125, tempo: tempo, energy: Reading(49.7, confidence: 0.72),
                          loudness: Reading(-9.84), leadingQuiet: Reading(0.31),
                          trailingQuiet: Reading(2.06, confidence: 0.4, issue: .uncertainEdge), flags: flags)
    }

    @Test func showsEveryReadingWithItsUnit() {
        let rows = AnalysisReadout.rows(measurements())
        #expect(rows.map(\.label) == ["Tempo", "Energy", "Loudness", "Quiet at start", "Quiet at end", "Length"])
        #expect(rows.map(\.value) == ["146 BPM", "50 / 100", "-9.8 LUFS", "0.3 s", "2.1 s", "2:05"])
    }

    @Test func showsConfidenceWhereItVaries() {
        let rows = AnalysisReadout.rows(measurements())
        #expect(rows.map(\.confidence) == ["90%", "72%", nil, "100%", "40%", nil])
    }

    @Test func explainsUnknownAndDoubtfulReadings() {
        let rows = AnalysisReadout.rows(measurements(tempo: .unknown(.unstablePulse)))
        #expect(rows[0].value == "Unknown")
        #expect(rows[0].confidence == nil)
        #expect(rows[0].note == MeasurementIssue.unstablePulse.explanation)
        #expect(rows[4].note == MeasurementIssue.uncertainEdge.explanation)
        #expect(rows[1].note == nil)
    }

    @Test func listsFileProblemsInAStableOrder() {
        let notes = AnalysisReadout.fileNotes(measurements(flags: [.invalidSamples, .durationMismatch]))
        #expect(notes == [MeasurementIssue.durationMismatch.explanation, MeasurementIssue.invalidSamples.explanation])
    }
}
