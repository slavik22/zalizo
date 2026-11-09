import Foundation

struct ExerciseRecords: Equatable {
    var bestScore: Double?
    var heaviestWeight: Double?
    var bestSetVolume: Double?
    var sessionCount = 0
}

struct PersonalRecord: Hashable, Identifiable {
    let exerciseName: String
    let title: String
    let value: String
    var id: String { exerciseName + "|" + title }
}

struct ProgressPoint: Hashable, Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct ExerciseHistoryEntry: Identifiable {
    let sessionID: UUID
    let sessionName: String
    let date: Date
    let exercise: LoggedExercise
    var id: UUID { exercise.id }
}

struct WeekStat: Hashable, Identifiable {
    let weekStart: Date
    let sessionCount: Int
    let volume: Double
    var id: Date { weekStart }
}

/// Чиста аналітика над історією: попередні результати, рекорди, графік прогресу.
/// Не має стану і побічних ефектів — легко тестується.
struct ProgressAnalyzer {
    /// Лише завершені тренування, у хронологічному порядку.
    private let sessions: [TrainingSession]

    init(sessions: [TrainingSession]) {
        self.sessions = sessions
            .filter { $0.finishedAt != nil }
            .sorted { $0.startedAt < $1.startedAt }
    }

    func entries(for exerciseID: String, before date: Date = .distantFuture) -> [ExerciseHistoryEntry] {
        sessions
            .filter { $0.startedAt < date }
            .flatMap { session in
                session.exercises
                    .filter { $0.exerciseID == exerciseID && !$0.completedSets.isEmpty }
                    .map { ExerciseHistoryEntry(sessionID: session.id, sessionName: session.name, date: session.startedAt, exercise: $0) }
            }
    }

    /// Підходи з останнього тренування, де була ця вправа (колонка «Попереднє»).
    func lastSets(for exerciseID: String, before date: Date = .distantFuture) -> [SetValues]? {
        entries(for: exerciseID, before: date).last?.exercise.completedSets.map(\.values)
    }

    func records(for exerciseID: String, before date: Date = .distantFuture) -> ExerciseRecords {
        let entries = entries(for: exerciseID, before: date)
        var records = ExerciseRecords(sessionCount: Set(entries.map(\.sessionID)).count)
        for entry in entries {
            let strategy = entry.exercise.tracking.strategy
            for set in entry.exercise.completedSets {
                records.bestScore = max(records.bestScore ?? 0, strategy.score(of: set.values))
                if entry.exercise.tracking == .weightReps, let weight = set.values.weight {
                    records.heaviestWeight = max(records.heaviestWeight ?? 0, weight)
                }
                let volume = strategy.volume(of: set.values)
                if volume > 0 {
                    records.bestSetVolume = max(records.bestSetVolume ?? 0, volume)
                }
            }
        }
        return records
    }

    /// Найкращий результат у кожному тренуванні — для графіка.
    func progress(for exerciseID: String) -> [ProgressPoint] {
        entries(for: exerciseID).compactMap { entry in
            entry.exercise.bestScore.map { ProgressPoint(date: entry.date, value: $0) }
        }
    }

    /// Нові рекорди в тренуванні порівняно з усім, що було до нього.
    /// Для першого виконання вправи рекорд не рахуємо — не було з чим порівнювати.
    func personalRecords(in session: TrainingSession) -> [PersonalRecord] {
        session.exercises.flatMap { exercise -> [PersonalRecord] in
            guard let best = exercise.bestScore else { return [] }
            let prior = records(for: exercise.exerciseID, before: session.startedAt)
            guard prior.sessionCount > 0 else { return [] }

            let strategy = exercise.tracking.strategy
            var result: [PersonalRecord] = []
            if best > (prior.bestScore ?? 0) + 0.001 {
                result.append(PersonalRecord(exerciseName: exercise.exerciseName, title: strategy.scoreTitle, value: strategy.formatScore(best)))
            }
            if exercise.tracking == .weightReps,
               let heaviest = exercise.completedSets.compactMap(\.values.weight).max(),
               heaviest > (prior.heaviestWeight ?? 0) {
                result.append(PersonalRecord(exerciseName: exercise.exerciseName, title: "Найбільша вага", value: "\(WeightFormatter.string(heaviest)) кг"))
            }
            return result
        }
    }

    func weeklyStats(weeks: Int, now: Date, calendar: Calendar = .current) -> [WeekStat] {
        (0..<weeks).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .weekOfYear, value: -offset, to: now),
                  let week = calendar.dateInterval(of: .weekOfYear, for: day) else { return nil }
            let inWeek = sessions.filter { week.contains($0.startedAt) }
            return WeekStat(weekStart: week.start, sessionCount: inWeek.count, volume: inWeek.reduce(0) { $0 + $1.totalVolume })
        }
    }
}
