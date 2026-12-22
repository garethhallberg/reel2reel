import SwiftUI

/// Shows one track's readings, measuring it first if there's no saved result for this copy of the file.
struct AnalysisSheet: View {
    let track: Track
    @Environment(\.dismiss) private var dismiss
    @Environment(LibraryController.self) private var library
    @State private var outcome: CachedAnalyser.Outcome?
    @State private var message: String?
    /// Goes up with each Measure Again, which restarts the task.
    @State private var attempt = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title).font(.title2.bold()).lineLimit(2)
                Text(track.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            if let outcome {
                readings(outcome.measurements)
                if let problem = outcome.saveProblem {
                    Text("These readings couldn't be saved: \(problem)").font(.caption)
                } else if outcome.wasSaved {
                    Text("Saved from an earlier listen.").font(.caption).foregroundStyle(.secondary)
                }
            } else if let message {
                Text(message).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Listening to the recording…")
                }
            }
            HStack {
                Button("Measure Again") {
                    outcome = nil
                    message = nil
                    attempt += 1
                }
                .disabled(outcome == nil && message == nil)
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 440)
        .task(id: attempt) { await analyse(again: attempt > 0) }
    }

    private func readings(_ result: TrackMeasurements) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(AnalysisReadout.rows(result)) { row in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(row.label)
                        Spacer()
                        Text(row.value).font(.panel(14, weight: .semibold))
                        Text(row.confidence.map { "\($0) sure" } ?? "")
                            .font(.panel(11)).foregroundStyle(.secondary)
                            .frame(width: 80, alignment: .trailing)
                    }
                    if let note = row.note {
                        Text(note).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            ForEach(AnalysisReadout.fileNotes(result), id: \.self) { note in
                Label(note, systemImage: "exclamationmark.triangle").font(.caption)
            }
        }
        .textSelection(.enabled)
    }

    /// Reads the file away from the main actor. Closing the panel cancels it.
    private func analyse(again: Bool) async {
        let url = track.url
        let tagged = track.hasDuration ? track.duration : nil
        let analyser = library.analyser
        let work = Task.detached(priority: .utility) {
            try await analyser.result(for: url, taggedDuration: tagged, again: again)
        }
        do {
            outcome = try await withTaskCancellationHandler {
                try await work.value
            } onCancel: {
                work.cancel()
            }
        } catch is CancellationError {
        } catch {
            message = error.localizedDescription
        }
    }
}
