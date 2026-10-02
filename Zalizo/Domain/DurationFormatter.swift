import Foundation

enum DurationFormatter {
    /// 75 → "1:15", 3725 → "1:02:05".
    static func string(from duration: TimeInterval) -> String {
        let total = max(0, Int(duration.rounded()))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        }
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// 5400 → "1 год 30 хв", 900 → "15 хв".
    static func hoursMinutes(_ duration: TimeInterval) -> String {
        let minutes = max(0, Int((duration / 60).rounded()))
        let hours = minutes / 60
        if hours == 0 { return "\(minutes) хв" }
        return minutes % 60 == 0 ? "\(hours) год" : "\(hours) год \(minutes % 60) хв"
    }

    /// Для таймера округлюємо вгору: поки лишилось 2.3 с, показуємо «0:03».
    static func countdown(from remaining: TimeInterval) -> String {
        string(from: max(0, remaining.rounded(.up)))
    }
}
