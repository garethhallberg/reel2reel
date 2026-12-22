import SwiftUI

/// Measures one track on request and shows the readings. Nothing is saved.
struct AnalysisSheet: View {
    let track: Track
    @Environment(\.dismiss) private var dismiss
    @State private var result: TrackMeasurements?
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(track.title).font(.title2.bold()).lineLimit(2)
                Text(track.artist).foregroundStyle(.secondary).lineLimit(1)
            }
            if let result {
                readings(result)
            } else if let message {
                Text(message).fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text("Listening to the recording…")
                }
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22)
        .frame(width: 440)
        .task { await analyse() }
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
    private func analyse() async {
        let url = track.url
        let tagged = track.hasDuration ? track.duration : nil
        let work = Task.detached(priority: .utility) {
            try TrackAnalyser.measure(url, taggedDuration: tagged)
        }
        do {
            result = try await withTaskCancellationHandler {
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
