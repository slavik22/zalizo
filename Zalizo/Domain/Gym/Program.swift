import Foundation

/// Вправа в програмі з запланованими підходами.
struct PlannedExercise: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var exerciseID: String
    var sets: [SetValues]
    var restSeconds: Int = 90
    var note: String = ""

    static func defaultSets(for tracking: TrackingType) -> [SetValues] {
        let set: SetValues = switch tracking {
        case .weightReps, .reps: SetValues(reps: 10)
        case .duration: SetValues(duration: 60)
        }
        return Array(repeating: set, count: 3)
    }
}

/// Посилання на інтервальне тренування — так інтервальний таймер вбудовується в програму залу.
struct IntervalReference: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var workoutID: UUID
}

enum ProgramItem: Codable, Hashable, Identifiable, Sendable {
    case exercise(PlannedExercise)
    case intervals(IntervalReference)

    var id: UUID {
        switch self {
        case .exercise(let plan): plan.id
        case .intervals(let reference): reference.id
        }
    }
}

/// Програма тренування (наприклад, «Push»): шаблон, з якого стартує сесія.
struct Program: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var items: [ProgramItem] = []
    var createdAt = Date()

    var plannedExercises: [PlannedExercise] {
        items.compactMap { if case .exercise(let plan) = $0 { plan } else { nil } }
    }
}

// MARK: - Короткі конструктори пунктів програми

extension ProgramItem {
    /// Вправа з однаковими підходами: `.lift("bench-press", sets: 4, reps: 8, weight: 60)`.
    static func lift(_ exerciseID: String, sets: Int, reps: Int, weight: Double? = nil, rest: Int = 90) -> ProgramItem {
        .exercise(PlannedExercise(
            exerciseID: exerciseID,
            sets: Array(repeating: SetValues(weight: weight, reps: reps), count: sets),
            restSeconds: rest
        ))
    }

    /// Вправа на час: `.timed("plank", sets: 3, seconds: 60)`.
    static func timed(_ exerciseID: String, sets: Int, seconds: TimeInterval, rest: Int = 60) -> ProgramItem {
        .exercise(PlannedExercise(
            exerciseID: exerciseID,
            sets: Array(repeating: SetValues(duration: seconds), count: sets),
            restSeconds: rest
        ))
    }
}

// MARK: - Шаблони

/// Готові програми.
enum ProgramTemplate: String, CaseIterable, Identifiable {
    case push, pull, legs, fullBody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .push: "Push"
        case .pull: "Pull"
        case .legs: "Legs"
        case .fullBody: "Full Body + фінішер"
        }
    }

    var subtitle: String {
        switch self {
        case .push: "Груди, плечі, трицепс"
        case .pull: "Спина, біцепс"
        case .legs: "Ноги та прес"
        case .fullBody: "Усе тіло й інтервальний фінішер"
        }
    }

    /// `finisher` — інтервальне тренування, яке додається в кінець (для Full Body).
    func make(finisher: UUID? = nil) -> Program {
        switch self {
        case .push:
            Program(name: title, items: [
                .lift("bench-press", sets: 4, reps: 8, weight: 60, rest: 120),
                .lift("incline-dumbbell-press", sets: 3, reps: 10, weight: 22),
                .lift("overhead-press", sets: 3, reps: 8, weight: 40),
                .lift("lateral-raise", sets: 3, reps: 12, weight: 8, rest: 60),
                .lift("triceps-pushdown", sets: 3, reps: 12, weight: 25, rest: 60),
            ])
        case .pull:
            Program(name: title, items: [
                .lift("deadlift", sets: 3, reps: 5, weight: 100, rest: 180),
                .lift("pull-up", sets: 3, reps: 8),
                .lift("barbell-row", sets: 3, reps: 8, weight: 60),
                .lift("lat-pulldown", sets: 3, reps: 10, weight: 50),
                .lift("hammer-curl", sets: 3, reps: 12, weight: 14, rest: 60),
            ])
        case .legs:
            Program(name: title, items: [
                .lift("squat", sets: 4, reps: 8, weight: 80, rest: 150),
                .lift("romanian-deadlift", sets: 3, reps: 10, weight: 70, rest: 120),
                .lift("leg-press", sets: 3, reps: 12, weight: 140),
                .lift("lying-leg-curl", sets: 3, reps: 12, weight: 35, rest: 60),
                .lift("standing-calf-raise", sets: 4, reps: 15, weight: 60, rest: 60),
                .timed("plank", sets: 3, seconds: 60),
            ])
        case .fullBody:
            Program(name: title, items: [
                .lift("squat", sets: 3, reps: 8, weight: 70, rest: 120),
                .lift("bench-press", sets: 3, reps: 8, weight: 55, rest: 120),
                .lift("dumbbell-row", sets: 3, reps: 10, weight: 24),
                .lift("dumbbell-shoulder-press", sets: 3, reps: 10, weight: 16),
            ] + (finisher.map { [.intervals(IntervalReference(workoutID: $0))] } ?? []))
        }
    }
}
