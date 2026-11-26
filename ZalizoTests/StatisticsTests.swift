import Foundation
import Testing
@testable import Zalizo

@Suite("StatisticsCalculator")
struct StatisticsTests {
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        calendar.firstWeekday = 2
        return calendar
    }()

    /// 2026-11-02 — понеділок.
    private func date(_ day: Int, hour: Int = 18) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    private func session(_ day: Int, _ exerciseID: String, sets: [(Double, Int)], minutes: Double = 60, program: UUID? = nil) -> TrainingSession {
        let exercise = ExerciseCatalog.byID[exerciseID]!
        let start = date(day)
        return TrainingSession(
            name: "T", programID: program, startedAt: start, finishedAt: start.addingTimeInterval(minutes * 60),
            items: [.exercise(LoggedExercise(
                exerciseID: exercise.id, exerciseName: exercise.name, tracking: exercise.tracking,
                sets: sets.map { LoggedSet(values: SetValues(weight: $0.0, reps: $0.1), isCompleted: true) }
            ))]
        )
    }

    private var calculator: StatisticsCalculator {
        StatisticsCalculator(sessions: [
            session(3, "bench-press", sets: [(60, 10), (60, 8)]),          // тиждень 1
            session(5, "squat", sets: [(80, 5), (80, 5), (80, 5)]),          // тиждень 1
            session(12, "bench-press", sets: [(65, 8)], minutes: 45),       // тиждень 2
            session(26, "lying-leg-curl", sets: [(40, 12)]),                // тиждень 4
            TrainingSession(name: "Активне", startedAt: date(27), items: []),
        ], calendar: calendar)
    }

    @Test func summaryAndPreviousPeriod() {
        let interval = DateInterval(start: date(1), end: date(30))
        let summary = calculator.summary(in: interval)
        #expect(summary.sessions == 4)
        #expect(summary.volume == 600 + 480 + 1200 + 520 + 480)
        #expect(summary.sets == 7)
        #expect(summary.reps == 10 + 8 + 15 + 8 + 12)
        #expect(summary.duration == (60 + 60 + 45 + 60) * 60)

        let previous = calculator.previous(interval)
        #expect(previous.end == interval.start)
        #expect(previous.duration == interval.duration)
        #expect(StatsSummary.change(120, 100) == 0.2)
        #expect(StatsSummary.change(5, 0) == nil)
    }

    @Test func weeklySeriesIsZeroFilled() {
        let points = calculator.series(.sessions, range: .month, now: date(29))
        #expect(points.count == 5)
        #expect(points.map(\.value) == [0, 2, 1, 0, 1]) // перший тиждень — 26.10–01.11
        #expect(points.map(\.date) == points.map(\.date).sorted())
    }

    @Test func metricValuesAndFormatting() {
        let s = session(3, "bench-press", sets: [(60, 10)], minutes: 90)
        #expect(SessionMetric.volume.value(of: s) == 600)
        #expect(SessionMetric.reps.value(of: s) == 10)
        #expect(SessionMetric.duration.value(of: s) == 90)
        #expect(SessionMetric.duration.format(90) == "1 год 30 хв")
        #expect(DurationFormatter.hoursMinutes(15 * 60) == "15 хв")
    }

    @Test func muscleDistribution() {
        let shares = calculator.muscleDistribution(in: DateInterval(start: date(1), end: date(30)))
        #expect(shares.map(\.muscle) == [.chest, .quads, .hamstrings])
        #expect(shares.map(\.sets) == [3, 3, 1])
        #expect(abs(shares.reduce(0) { $0 + $1.fraction } - 1) < 0.0001)
    }

    @Test func heatmapCoversWholeWeeks() {
        let days = calculator.dailyActivity(weeks: 4, now: date(26))
        #expect(days.count == 28)
        #expect(calendar.component(.weekday, from: days[0].date) == 2) // понеділок
        #expect(days.filter { $0.sessions > 0 }.count == 4)
        #expect(days.last!.isFuture)
    }

    @Test func weekStreak() {
        // Тиждень 4 (23–29) має тренування, тиждень 3 — ні.
        #expect(calculator.weekStreak(now: date(27)) == 1)
        // Із середини тижня 2: тижні 1 і 2 поспіль.
        #expect(calculator.weekStreak(now: date(13)) == 2)
        // Поточний тиждень 3 порожній — рахуємо від минулого.
        #expect(calculator.weekStreak(now: date(18)) == 2)
    }

    @Test func topExercisesAndRecords() {
        let top = calculator.topExercises(in: DateInterval(start: date(1), end: date(30)), limit: 2)
        #expect(top.count == 2)
        #expect(top[0].sets == 3)
        let bench = top.first { $0.exerciseID == "bench-press" }
        #expect(bench?.sessions == 2)
        #expect(bench?.trend.count == 2)

        let records = calculator.recentRecords(limit: 5)
        #expect(records.first?.record.exerciseName == "Bench Press")
        #expect(records.first?.date == date(12))
    }

    @Test func programSeriesPerSession() {
        let program = UUID()
        let calculator = StatisticsCalculator(sessions: [
            session(3, "bench-press", sets: [(60, 10)], program: program),
            session(10, "bench-press", sets: [(62.5, 10)], program: program),
            session(11, "squat", sets: [(80, 5)]),
        ], calendar: calendar)
        let points = calculator.programSeries(program, metric: .volume)
        #expect(points.map(\.value) == [600, 625])
    }
}
