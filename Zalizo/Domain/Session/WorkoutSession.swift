import Foundation
import Observation

/// Контекст патерну State і суб'єкт патерну Observer.
/// Сесія володіє розкладом, делегує команди поточному стану
/// і розсилає події спостерігачам.
@Observable
final class WorkoutSession {
    let workout: Workout
    let schedule: [ScheduledInterval]
    let totalDuration: TimeInterval

    private(set) var phase: SessionPhase = .idle
    private(set) var elapsed: TimeInterval = 0
    private(set) var currentIndex: Int = 0

    @ObservationIgnored private var state: any SessionState = IdleState()
    @ObservationIgnored private let clock: any TimeSource
    @ObservationIgnored private var observers: [WeakObserver] = []
    @ObservationIgnored private var lastCountdownSecond: Int?

    init(workout: Workout, clock: any TimeSource = SystemTimeSource()) {
        self.workout = workout
        self.clock = clock
        self.schedule = workout.schedule()
        self.totalDuration = schedule.last?.endOffset ?? 0
    }

    // MARK: - Observer

    func addObserver(_ observer: any WorkoutSessionObserver) {
        observers.removeAll { $0.value == nil }
        observers.append(WeakObserver(value: observer))
    }

    private func notify(_ event: (any WorkoutSessionObserver) -> Void) {
        observers.compactMap(\.value).forEach(event)
    }

    // MARK: - Commands (делегуються поточному стану)

    func start() {
        guard !schedule.isEmpty else { return }
        state.start(self, at: clock.now)
        if phase == .running, let first = schedule.first {
            notify { $0.session(self, didBegin: first) }
        }
    }

    func pause() { state.pause(self, at: clock.now) }
    func resume() { state.resume(self, at: clock.now) }

    func togglePause() {
        switch phase {
        case .idle: start()
        case .running: pause()
        case .paused: resume()
        case .finished: break
        }
    }

    /// Перейти до початку наступного інтервалу (або завершити, якщо це останній).
    func skip() {
        guard phase == .running || phase == .paused else { return }
        let nextIndex = currentIndex + 1
        guard schedule.indices.contains(nextIndex) else {
            finish()
            return
        }
        state.seek(self, to: schedule[nextIndex].startOffset, at: clock.now)
        tick()
    }

    /// Викликається з UI кілька разів на секунду. Оновлює час і генерує події.
    func tick() {
        guard phase == .running || phase == .paused else { return }
        let value = state.elapsed(at: clock.now)
        if value >= totalDuration {
            finish()
        } else {
            update(elapsed: value)
        }
    }

    // MARK: - State transitions

    /// Викликається лише станами. `internal`, бо стани живуть в окремих файлах.
    func transition(to newState: any SessionState) {
        state = newState
        if phase != newState.phase {
            phase = newState.phase
            notify { $0.session(self, didChangePhase: newState.phase) }
        }
    }

    private func finish() {
        guard phase != .finished else { return }
        elapsed = totalDuration
        currentIndex = max(0, schedule.count - 1)
        transition(to: FinishedState(total: totalDuration))
        notify { $0.sessionDidFinish(self) }
    }

    private func update(elapsed value: TimeInterval) {
        elapsed = value
        let index = intervalIndex(at: value)
        if index != currentIndex {
            currentIndex = index
            lastCountdownSecond = nil
            notify { $0.session(self, didBegin: self.schedule[index]) }
        }

        let secondsLeft = Int(remainingInCurrent.rounded(.up))
        if phase == .running, (1...3).contains(secondsLeft), secondsLeft != lastCountdownSecond {
            lastCountdownSecond = secondsLeft
            notify { $0.session(self, countdown: secondsLeft) }
        }
    }

    private func intervalIndex(at time: TimeInterval) -> Int {
        schedule.lastIndex { $0.startOffset <= time } ?? 0
    }

    // MARK: - Derived values for UI

    var current: ScheduledInterval? {
        schedule.indices.contains(currentIndex) ? schedule[currentIndex] : nil
    }

    var next: ScheduledInterval? {
        schedule.indices.contains(currentIndex + 1) ? schedule[currentIndex + 1] : nil
    }

    var remainingInCurrent: TimeInterval {
        guard let current else { return 0 }
        return max(0, current.endOffset - elapsed)
    }

    /// 0…1 — прогрес поточного інтервалу.
    var intervalProgress: Double {
        guard let current, current.interval.duration > 0 else { return 0 }
        return min(1, max(0, (elapsed - current.startOffset) / current.interval.duration))
    }

    /// 0…1 — прогрес усього тренування.
    var totalProgress: Double {
        totalDuration > 0 ? min(1, elapsed / totalDuration) : 0
    }

    var remainingTotal: TimeInterval { max(0, totalDuration - elapsed) }
}
