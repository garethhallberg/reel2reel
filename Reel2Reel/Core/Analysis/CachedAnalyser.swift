import Foundation

/// Measures a track once and remembers the answer until the file or the analyser changes.
struct CachedAnalyser: Sendable {
    struct Outcome: Sendable {
        let measurements: TrackMeasurements
        /// True when this came from an earlier run, without reading the recording.
        let wasSaved: Bool
        /// Why the result couldn't be kept. The measurements are still good.
        var saveProblem: String?
    }

    let cache: MeasurementCache
    let measure: @Sendable (URL, TimeInterval?) throws -> TrackMeasurements

    init(cache: MeasurementCache,
         measure: @escaping @Sendable (URL, TimeInterval?) throws -> TrackMeasurements = {
             try TrackAnalyser.measure($0, taggedDuration: $1)
         }) {
        self.cache = cache
        self.measure = measure
    }

    /// - Parameter again: Ignore anything saved, including an earlier failure.
    func result(for url: URL, taggedDuration: TimeInterval? = nil, again: Bool = false) async throws -> Outcome {
        let path = url.path(percentEncoded: false)
        guard var revision = FileRevision(of: url) else { throw AnalysisError.unavailable }
        if !again {
            switch await cache.saved(path, revision) {
            case .measured(let results): return Outcome(measurements: results, wasSaved: true)
            case .failed(let reason): throw AnalysisError.failedBefore(reason)
            case nil: break
            }
        }

        // A second try covers a file replaced during the read, and a read error that passes.
        var problem: AnalysisError = .changing
        for _ in 0..<2 {
            let attempt = Result { try measure(url, taggedDuration) }
            try Task.checkCancellation()
            guard let after = FileRevision(of: url) else { throw AnalysisError.unavailable }
            guard after == revision else {
                revision = after
                problem = .changing
                continue
            }
            switch attempt {
            case .success(let results):
                var outcome = Outcome(measurements: results, wasSaved: false)
                do {
                    try await cache.save(results, for: path, revision)
                } catch {
                    outcome.saveProblem = error.localizedDescription
                }
                return outcome
            case .failure(let error):
                problem = error as? AnalysisError ?? .unreadable(error.localizedDescription)
                if case .unreadable = problem { continue }
            }
            break
        }
        if problem != .changing {
            try? await cache.saveFailure(problem.localizedDescription, for: path, revision)
        }
        throw problem
    }
}
