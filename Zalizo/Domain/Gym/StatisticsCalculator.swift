import Foundation

enum StatsRange: String, CaseIterable, Identifiable {
    case month, quarter, year, all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .month: "4 тижні"
        case .quarter: "3 місяці"
        case .year: "Рік"
        case .all: "Усе"
        }
    }

    /// Крок агрегації для графіка.
    var bucket: Calendar.Component {
        switch self {
        case .month, .quarter: .weekOfYear
        case .year, .all: .month
        }
    }
}

/// Метрика тренування. Кожен випадок знає, як порахувати й відформатувати своє значення,
/// тож графіки працюють з будь-якою метрикою однаково.
enum SessionMetric: String, CaseIterable, Identifiable {
    case volume, reps, duration, sessions, sets

    var id: String { rawValue }

    var title: String {
        switch self {
        case .volume: "Об'єм"
        case .reps: "Повтори"
        case .duration: "Час"
        case .sessions: "Тренування"
        case .sets: "Підходи"
        }
    }

    func value(of session: TrainingSession) -> Double {
        switch self {
        case .volume: session.totalVolume
        case .reps: Double(session.totalReps)
        case .duration: session.duration / 60
        case .sessions: 1
        case .sets: Double(session.completedSetCount)
        }
    }

    func format(_ value: Double) -> String {
        switch self {
        case .volume: WeightFormatter.volume(value)
        case .reps: "\(Int(value.rounded())) повт"
        case .duration: DurationFormatter.hoursMinutes(value * 60)
        case .sessions: "\(Int(value.rounded()))"
        case .sets: "\(Int(value.rounded()))"
        }
    }
}

struct StatsSummary: Equatable {
    var sessions = 0
    var volume = 0.0
    var duration: TimeInterval = 0
    var sets = 0
    var reps = 0

    /// Відносна зміна до попереднього періоду; `nil`, якщо порівнювати нема з чим.
    static func change(_ current: Double, _ previous: Double) -> Double? {
        previous > 0 ? (current - previous) / previous : nil
    }
}

struct MetricPoint: Hashable, Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct MuscleShare: Hashable, Identifiable {
    let muscle: MuscleGroup
    let sets: Int
    let fraction: Double
    var id: MuscleGroup { muscle }
}

struct DayActivity: Hashable, Identifiable {
    let date: Date
    let sessions: Int
    let volume: Double
    let isFuture: Bool
    var id: Date { date }
}

struct ExerciseUsage: Identifiable {
    let exerciseID: String
    let name: String
    let tracking: TrackingType
    let sets: Int
    let sessions: Int
    let trend: [ProgressPoint]
    var id: String { exerciseID }
}

struct RecordEvent: Identifiable {
    let date: Date
    let record: PersonalRecord
    var id: String { "\(date.timeIntervalSinceReferenceDate)|\(record.id)" }
}

/// Агрегована статистика за історією. Чиста структура без стану: календар і
/// джерело груп м'язів інжектуються, тож результати детерміновані й тестуються.
struct StatisticsCalculator {
    private let sessions: [TrainingSession]
    private let calendar: Calendar
    private let muscleLookup: (String) -> MuscleGroup?

    init(
        sessions: [TrainingSession],
        calendar: Calendar = .current,
        muscle: @escaping (String) -> MuscleGroup? = { ExerciseCatalog.byID[$0]?.muscle }
    ) {
        self.sessions = sessions.filter { $0.finishedAt != nil }.sorted { $0.startedAt < $1.startedAt }
        self.calendar = calendar
        self.muscleLookup = muscle
    }

    var isEmpty: Bool { sessions.isEmpty }

    // MARK: - Періоди

    func interval(for range: StatsRange, now: Date) -> DateInterval {
        let start: Date = switch range {
        case .month: calendar.date(byAdding: .day, value: -28, to: now) ?? now
        case .quarter: calendar.date(byAdding: .month, value: -3, to: now) ?? now
        case .year: calendar.date(byAdding: .year, value: -1, to: now) ?? now
        case .all: sessions.first?.startedAt ?? now
        }
        return DateInterval(start: min(start, now), end: now)
    }

    /// Такий самий за довжиною період безпосередньо перед даним.
    func previous(_ interval: DateInterval) -> DateInterval {
        DateInterval(start: interval.start.addingTimeInterval(-interval.duration), end: interval.start)
    }

    func sessions(in interval: DateInterval) -> [TrainingSession] {
        sessions.filter { $0.startedAt >= interval.start && $0.startedAt < interval.end }
    }

    // MARK: - Підсумки

    func summary(in interval: DateInterval) -> StatsSummary {
        sessions(in: interval).reduce(into: StatsSummary()) { summary, session in
            summary.sessions += 1
            summary.volume += session.totalVolume
            summary.duration += session.duration
            summary.sets += session.completedSetCount
            summary.reps += session.totalReps
        }
    }

    /// Значення метрики по тижнях або місяцях (порожні періоди — нулі, щоб графік не мав «дір»).
    func series(_ metric: SessionMetric, range: StatsRange, now: Date) -> [MetricPoint] {
        let interval = interval(for: range, now: now)
        let items = sessions(in: interval)
        guard var cursor = calendar.dateInterval(of: range.bucket, for: interval.start)?.start else { return [] }

        var points: [MetricPoint] = []
        while cursor <= interval.end, points.count < 500 {
            guard let bucket = calendar.dateInterval(of: range.bucket, for: cursor) else { break }
            let value = items
                .filter { $0.startedAt >= bucket.start && $0.startedAt < bucket.end }
                .reduce(0) { $0 + metric.value(of: $1) }
            points.append(MetricPoint(date: bucket.start, value: value))
            cursor = bucket.end
        }
        return points
    }

    /// Підходи за групами м'язів.
    func muscleDistribution(in interval: DateInterval) -> [MuscleShare] {
        var counts: [MuscleGroup: Int] = [:]
        for session in sessions(in: interval) {
            for exercise in session.exercises {
                guard let muscle = muscleLookup(exercise.exerciseID) else { continue }
                counts[muscle, default: 0] += exercise.completedSets.count
            }
        }
        let total = counts.values.reduce(0, +)
        guard total > 0 else { return [] }
        return counts
            .map { MuscleShare(muscle: $0.key, sets: $0.value, fraction: Double($0.value) / Double(total)) }
            .sorted { $0.sets != $1.sets ? $0.sets > $1.sets : $0.muscle.rawValue < $1.muscle.rawValue }
    }

    /// Дні для теплової карти: `weeks` повних тижнів, що закінчуються поточним.
    func dailyActivity(weeks: Int, now: Date) -> [DayActivity] {
        guard let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now),
              let start = calendar.date(byAdding: .weekOfYear, value: -(weeks - 1), to: currentWeek.start) else { return [] }
        let today = calendar.startOfDay(for: now)
        return (0..<(weeks * 7)).compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { return nil }
            let dayStart = calendar.startOfDay(for: day)
            let items = sessions.filter { calendar.isDate($0.startedAt, inSameDayAs: dayStart) }
            return DayActivity(
                date: dayStart,
                sessions: items.count,
                volume: items.reduce(0) { $0 + $1.totalVolume },
                isFuture: dayStart > today
            )
        }
    }

    /// Скільки тижнів поспіль було хоча б одне тренування.
    /// Поточний тиждень без тренувань серію не обриває — він ще не закінчився.
    func weekStreak(now: Date) -> Int {
        func week(containing date: Date) -> DateInterval? { calendar.dateInterval(of: .weekOfYear, for: date) }
        func hasSessions(_ week: DateInterval) -> Bool {
            sessions.contains { $0.startedAt >= week.start && $0.startedAt < week.end }
        }

        guard var week = week(containing: now) else { return 0 }
        if !hasSessions(week) {
            guard let previous = self.previousWeek(before: week) else { return 0 }
            week = previous
        }
        var streak = 0
        while hasSessions(week) {
            streak += 1
            guard let previous = previousWeek(before: week) else { break }
            week = previous
        }
        return streak
    }

    private func previousWeek(before week: DateInterval) -> DateInterval? {
        calendar.dateInterval(of: .weekOfYear, for: week.start.addingTimeInterval(-1))
    }

    /// Вправи з найбільшою кількістю підходів за період.
    func topExercises(in interval: DateInterval, limit: Int = 5) -> [ExerciseUsage] {
        let items = sessions(in: interval)
        var sets: [String: Int] = [:]
        var sessionCounts: [String: Int] = [:]
        var latest: [String: LoggedExercise] = [:]
        for session in items {
            var seen = Set<String>()
            for exercise in session.exercises {
                sets[exercise.exerciseID, default: 0] += exercise.completedSets.count
                if seen.insert(exercise.exerciseID).inserted {
                    sessionCounts[exercise.exerciseID, default: 0] += 1
                }
                latest[exercise.exerciseID] = exercise
            }
        }
        let analyzer = ProgressAnalyzer(sessions: items)
        return sets
            .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
            .prefix(limit)
            .compactMap { id, count in
                guard let exercise = latest[id] else { return nil }
                return ExerciseUsage(
                    exerciseID: id,
                    name: exercise.exerciseName,
                    tracking: exercise.tracking,
                    sets: count,
                    sessions: sessionCounts[id] ?? 0,
                    trend: analyzer.progress(for: id)
                )
            }
    }

    /// Останні встановлені рекорди (від найновіших).
    func recentRecords(limit: Int = 5) -> [RecordEvent] {
        let analyzer = ProgressAnalyzer(sessions: sessions)
        var events: [RecordEvent] = []
        for session in sessions.reversed() where events.count < limit {
            events += analyzer.personalRecords(in: session).map { RecordEvent(date: session.startedAt, record: $0) }
        }
        return Array(events.prefix(limit))
    }

    /// Метрика для кожного виконання програми — графік на екрані програми.
    func programSeries(_ programID: UUID, metric: SessionMetric) -> [MetricPoint] {
        sessions
            .filter { $0.programID == programID }
            .map { MetricPoint(date: $0.startedAt, value: metric.value(of: $0)) }
    }
}
