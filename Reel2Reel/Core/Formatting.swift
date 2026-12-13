import Foundation

extension TimeInterval {
    /// "4:07", or "1:02:09" past an hour.
    var clockString: String {
        guard isFinite, self > 0 else { return "0:00" }
        let total = Int(self.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return "\(hours):\(minutes.twoDigits):\(seconds.twoDigits)"
        }
        return "\(minutes):\(seconds.twoDigits)"
    }

    /// Four digits for the mechanical tape counter (MMSS), capped at 99:59.
    var counterDigits: [Character] {
        let total = isFinite && self > 0 ? min(Int(self.rounded(.down)), 99 * 60 + 59) : 0
        return Array((total / 60).twoDigits + (total % 60).twoDigits)
    }
}

extension Int {
    var twoDigits: String { self < 10 ? "0\(self)" : "\(self)" }
}
