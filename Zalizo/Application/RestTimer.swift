import Foundation
import Observation

/// Таймер відпочинку між підходами.
/// Перевикористовує інтервальний движок: відпочинок — це `Workout` з одним інтервалом,
/// тож State-машина, звук 3-2-1 і вібрація (Observer) працюють без жодного нового коду.
@Observable
final class RestTimer {
    private(set) var session: WorkoutSession?
    private(set) var total: TimeInterval = 0

    @ObservationIgnored private let clock: any TimeSource
    @ObservationIgnored private let sound = SoundCuePlayer()
    @ObservationIgnored private let haptics = HapticFeedback()

    init(clock: any TimeSource = SystemTimeSource()) {
        self.clock = clock
    }

    var isActive: Bool { session != nil }
    var remaining: TimeInterval { session?.remainingTotal ?? 0 }
    var progress: Double { total > 0 ? remaining / total : 0 }

    func start(seconds: TimeInterval) {
        guard seconds > 0 else {
            stop()
            return
        }
        let workout = Workout(name: "Відпочинок", steps: [
            .interval(Interval(name: "Відпочинок", kind: .rest, duration: seconds)),
        ])
        let session = WorkoutSession(workout: workout, clock: clock)
        session.addObserver(sound)
        session.addObserver(haptics)
        session.start()
        self.session = session
        total = seconds
    }

    /// +15 / −15 секунд.
    func adjust(by delta: TimeInterval) {
        guard isActive else { return }
        let newRemaining = remaining + delta
        let newTotal = max(total + delta, newRemaining)
        start(seconds: newRemaining)
        if isActive { total = newTotal }
    }

    func stop() {
        session = nil
    }

    func tick() {
        guard let session else { return }
        session.tick()
        if session.phase == .finished {
            self.session = nil
        }
    }
}
