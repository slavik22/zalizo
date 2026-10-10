import AudioToolbox
import UIKit

/// Конкретний спостерігач: звукові сигнали.
final class SoundCuePlayer: WorkoutSessionObserver {
    private enum Sound: SystemSoundID {
        case tick = 1057      // короткий «тік» на 3-2-1
        case begin = 1013     // новий інтервал
        case finish = 1025    // кінець тренування
    }

    private func play(_ sound: Sound) {
        AudioServicesPlaySystemSound(sound.rawValue)
    }

    func session(_ session: WorkoutSession, didBegin interval: ScheduledInterval) { play(.begin) }
    func session(_ session: WorkoutSession, countdown secondsLeft: Int) { play(.tick) }
    func sessionDidFinish(_ session: WorkoutSession) { play(.finish) }
}

/// Конкретний спостерігач: вібрація. Незалежний від звуку — можна вмикати окремо.
final class HapticFeedback: WorkoutSessionObserver {
    private let impact = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()

    func session(_ session: WorkoutSession, didBegin interval: ScheduledInterval) {
        impact.impactOccurred()
    }

    func sessionDidFinish(_ session: WorkoutSession) {
        notification.notificationOccurred(.success)
    }
}
