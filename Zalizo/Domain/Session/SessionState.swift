import Foundation

/// Фаза, яку бачить UI.
enum SessionPhase: Equatable, Sendable {
    case idle, running, paused, finished
}

/// **State.** Кожен стан таймера — окремий тип, що сам вирішує, як реагувати на команди.
/// Замість `if isRunning && !isPaused && ...` у сесії маємо поліморфний виклик `state.pause(...)`.
/// Недопустимі переходи (наприклад, pause у стані idle) просто нічого не роблять.
///
/// Час завжди рахується від `Date`, а не накопиченням «тіків»: таймер не «пливе»
/// і правильно доганяє реальний час після повернення застосунку з фону.
protocol SessionState {
    var phase: SessionPhase { get }
    func elapsed(at now: Date) -> TimeInterval

    func start(_ session: WorkoutSession, at now: Date)
    func pause(_ session: WorkoutSession, at now: Date)
    func resume(_ session: WorkoutSession, at now: Date)
    func seek(_ session: WorkoutSession, to elapsed: TimeInterval, at now: Date)
}

extension SessionState {
    func start(_ session: WorkoutSession, at now: Date) {}
    func pause(_ session: WorkoutSession, at now: Date) {}
    func resume(_ session: WorkoutSession, at now: Date) {}
    func seek(_ session: WorkoutSession, to elapsed: TimeInterval, at now: Date) {}
}

struct IdleState: SessionState {
    var phase: SessionPhase { .idle }
    func elapsed(at now: Date) -> TimeInterval { 0 }

    func start(_ session: WorkoutSession, at now: Date) {
        session.transition(to: RunningState(startedAt: now, elapsedBefore: 0))
    }
}

struct RunningState: SessionState {
    /// Момент останнього запуску/відновлення.
    let startedAt: Date
    /// Скільки часу вже пройшло до цього запуску (сума попередніх відрізків до пауз).
    let elapsedBefore: TimeInterval

    var phase: SessionPhase { .running }

    func elapsed(at now: Date) -> TimeInterval {
        elapsedBefore + now.timeIntervalSince(startedAt)
    }

    func pause(_ session: WorkoutSession, at now: Date) {
        session.transition(to: PausedState(elapsedValue: elapsed(at: now)))
    }

    func seek(_ session: WorkoutSession, to elapsed: TimeInterval, at now: Date) {
        session.transition(to: RunningState(startedAt: now, elapsedBefore: elapsed))
    }
}

struct PausedState: SessionState {
    let elapsedValue: TimeInterval

    var phase: SessionPhase { .paused }
    func elapsed(at now: Date) -> TimeInterval { elapsedValue }

    func resume(_ session: WorkoutSession, at now: Date) {
        session.transition(to: RunningState(startedAt: now, elapsedBefore: elapsedValue))
    }

    func seek(_ session: WorkoutSession, to elapsed: TimeInterval, at now: Date) {
        session.transition(to: PausedState(elapsedValue: elapsed))
    }
}

struct FinishedState: SessionState {
    let total: TimeInterval

    var phase: SessionPhase { .finished }
    func elapsed(at now: Date) -> TimeInterval { total }
}
