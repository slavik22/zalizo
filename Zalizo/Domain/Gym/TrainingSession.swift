import Foundation

/// Один підхід під час тренування.
struct LoggedSet: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    /// Що ввів користувач.
    var values = SetValues()
    /// Підказка: план програми або результат минулого тренування (показується як placeholder).
    var target = SetValues()
    var isCompleted = false
}

/// Вправа в журналі тренування. Назва й тип зберігаються «знімком»,
/// щоб історія не змінювалась, якщо вправу згодом перейменують чи видалять.
struct LoggedExercise: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var exerciseID: String
    var exerciseName: String
    var tracking: TrackingType
    var restSeconds: Int = 90
    var sets: [LoggedSet] = [LoggedSet()]

    var completedSets: [LoggedSet] { sets.filter(\.isCompleted) }

    var volume: Double {
        let strategy = tracking.strategy
        return completedSets.reduce(0) { $0 + strategy.volume(of: $1.values) }
    }

    var bestScore: Double? {
        let strategy = tracking.strategy
        return completedSets.map { strategy.score(of: $0.values) }.max()
    }
}

/// Інтервальне тренування всередині сесії залу.
struct LoggedIntervals: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var workoutID: UUID
    var workoutName: String
    var duration: TimeInterval
    var isCompleted = false
}

enum SessionItem: Codable, Hashable, Identifiable, Sendable {
    case exercise(LoggedExercise)
    case intervals(LoggedIntervals)

    var id: UUID {
        switch self {
        case .exercise(let exercise): exercise.id
        case .intervals(let intervals): intervals.id
        }
    }
}

/// Тренування — як активне, так і завершене (тоді `finishedAt != nil`).
struct TrainingSession: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var programID: UUID?
    var startedAt: Date
    var finishedAt: Date?
    var items: [SessionItem] = []

    var exercises: [LoggedExercise] {
        items.compactMap { if case .exercise(let exercise) = $0 { exercise } else { nil } }
    }

    var intervals: [LoggedIntervals] {
        items.compactMap { if case .intervals(let intervals) = $0 { intervals } else { nil } }
    }

    var duration: TimeInterval { (finishedAt ?? Date()).timeIntervalSince(startedAt) }
    var totalVolume: Double { exercises.reduce(0) { $0 + $1.volume } }
    var completedSetCount: Int { exercises.reduce(0) { $0 + $1.completedSets.count } }
    var totalReps: Int {
        exercises.reduce(0) { total, exercise in
            total + exercise.completedSets.reduce(0) { $0 + ($1.values.reps ?? 0) }
        }
    }
    var hasCompletedWork: Bool { completedSetCount > 0 || intervals.contains(where: \.isCompleted) }

    func exercise(id: UUID) -> LoggedExercise? {
        exercises.first { $0.id == id }
    }

    @discardableResult
    mutating func modifyExercise(_ id: UUID, _ change: (inout LoggedExercise) -> Void) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }),
              case .exercise(var exercise) = items[index] else { return false }
        change(&exercise)
        items[index] = .exercise(exercise)
        return true
    }

    @discardableResult
    mutating func modifyIntervals(_ id: UUID, _ change: (inout LoggedIntervals) -> Void) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }),
              case .intervals(var intervals) = items[index] else { return false }
        change(&intervals)
        items[index] = .intervals(intervals)
        return true
    }
}
