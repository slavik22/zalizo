import Foundation

/// **Observer.** Сесія сповіщає підписників про події, не знаючи, хто вони:
/// звук, вібрація, логування, статистика… Новий тип реакції додається без зміни сесії.
protocol WorkoutSessionObserver: AnyObject {
    func session(_ session: WorkoutSession, didBegin interval: ScheduledInterval)
    /// Останні 3 секунди інтервалу: 3, 2, 1.
    func session(_ session: WorkoutSession, countdown secondsLeft: Int)
    func session(_ session: WorkoutSession, didChangePhase phase: SessionPhase)
    func sessionDidFinish(_ session: WorkoutSession)
}

/// Порожні реалізації за замовчуванням: спостерігач реалізує лише те, що йому треба
/// (Interface Segregation без розбиття на кілька протоколів).
extension WorkoutSessionObserver {
    func session(_ session: WorkoutSession, didBegin interval: ScheduledInterval) {}
    func session(_ session: WorkoutSession, countdown secondsLeft: Int) {}
    func session(_ session: WorkoutSession, didChangePhase phase: SessionPhase) {}
    func sessionDidFinish(_ session: WorkoutSession) {}
}

/// Слабке посилання, щоб сесія не утримувала спостерігачів у пам'яті (уникаємо retain cycle).
struct WeakObserver {
    weak var value: (any WorkoutSessionObserver)?
}
