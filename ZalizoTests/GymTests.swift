import Foundation
import SwiftData
import Testing
@testable import Zalizo

private func day(_ n: Int) -> Date {
    Date(timeIntervalSinceReferenceDate: TimeInterval(n) * 86_400)
}

private func loggedBench(_ sets: [(Double, Int)], completed: Bool = true) -> LoggedExercise {
    LoggedExercise(
        exerciseID: "bench-press",
        exerciseName: "Bench Press",
        tracking: .weightReps,
        sets: sets.map { LoggedSet(values: SetValues(weight: $0.0, reps: $0.1), isCompleted: completed) }
    )
}

private func finishedSession(day n: Int, _ exercises: [LoggedExercise]) -> TrainingSession {
    TrainingSession(name: "Push", startedAt: day(n), finishedAt: day(n).addingTimeInterval(3600), items: exercises.map { .exercise($0) })
}

@Suite("Strategy: відстеження і оцінка 1ПМ")
struct TrackingTests {

    @Test func epleyEstimate() {
        #expect(OneRepMax.epley(weight: 100, reps: 1) == 100)
        #expect(OneRepMax.epley(weight: 100, reps: 10) == 100 * (1 + 10.0 / 30))
        #expect(OneRepMax.epley(weight: 0, reps: 5) == 0)
    }

    @Test func weightRepsScoreAndVolume() {
        let tracking = WeightRepsTracking()
        let set = SetValues(weight: 80, reps: 8)
        #expect(tracking.score(of: set) == OneRepMax.epley(weight: 80, reps: 8))
        #expect(tracking.volume(of: set) == 640)
    }

    @Test func strategiesDifferPerType() {
        #expect(TrackingType.weightReps.strategy.fields == [.weight, .reps])
        #expect(TrackingType.reps.strategy.fields == [.reps])
        #expect(TrackingType.duration.strategy.fields == [.duration])

        #expect(!TrackingType.weightReps.strategy.isComplete(SetValues(reps: 8)))
        #expect(TrackingType.weightReps.strategy.isComplete(SetValues(weight: 0, reps: 8)))
        #expect(TrackingType.reps.strategy.isComplete(SetValues(reps: 8)))
        #expect(TrackingType.reps.strategy.volume(of: SetValues(reps: 8)) == 0)
        #expect(TrackingType.duration.strategy.format(SetValues(duration: 90)) == "1:30")
    }

    @Test func setValuesSubscriptAndFill() {
        var values = SetValues()
        values[.reps] = 12
        values[.weight] = 62.5
        #expect(values.reps == 12)
        #expect(values[.weight] == 62.5)
        let filled = SetValues(weight: 70).filled(from: SetValues(weight: 50, reps: 5))
        #expect(filled == SetValues(weight: 70, reps: 5))
    }

    @Test func formatting() {
        #expect(WeightFormatter.string(60) == "60")
        #expect(WeightFormatter.string(62.5) == "62.5")
        #expect(WeightFormatter.parse("62,5") == 62.5)
        #expect(WeightFormatter.parse("") == nil)
        #expect(Plural.uk(1, "підхід", "підходи", "підходів") == "1 підхід")
        #expect(Plural.uk(3, "підхід", "підходи", "підходів") == "3 підходи")
        #expect(Plural.uk(11, "підхід", "підходи", "підходів") == "11 підходів")
        #expect(Plural.uk(22, "підхід", "підходи", "підходів") == "22 підходи")
    }
}

@Suite("Програми і шаблони")
struct ProgramTests {

    @Test func itemHelpersBuildPlannedSets() {
        let finisher = UUID()
        let program = Program(name: "Test", items: [
            .lift("bench-press", sets: 4, reps: 8, weight: 60),
            .timed("plank", sets: 2, seconds: 45),
            .intervals(IntervalReference(workoutID: finisher)),
        ])

        #expect(program.items.count == 3)
        #expect(program.plannedExercises.map(\.exerciseID) == ["bench-press", "plank"])
        #expect(program.plannedExercises[0].sets == Array(repeating: SetValues(weight: 60, reps: 8), count: 4))
        guard case .intervals(let reference) = program.items[2] else { Issue.record("no intervals"); return }
        #expect(reference.workoutID == finisher)
    }

    @Test func fullBodyFinisherIsOptional() {
        #expect(ProgramTemplate.fullBody.make(finisher: UUID()).items.count == 5)
        #expect(ProgramTemplate.fullBody.make().items.count == 4)
    }

    @Test func templatesUseOnlyKnownExercises() {
        for template in ProgramTemplate.allCases {
            let program = template.make(finisher: UUID())
            #expect(!program.plannedExercises.isEmpty)
            for plan in program.plannedExercises {
                #expect(ExerciseCatalog.byID[plan.exerciseID] != nil, "Невідома вправа \(plan.exerciseID)")
            }
        }
    }

    @Test func catalogIDsAreUnique() {
        #expect(ExerciseCatalog.byID.count == ExerciseCatalog.all.count)
    }
}

@Suite("Command: скасування дій у тренуванні")
struct CommandTests {
    let exercise = loggedBench([(60, 8)], completed: false)

    private var session: TrainingSession {
        TrainingSession(name: "T", startedAt: day(0), items: [.exercise(exercise)])
    }

    @Test(arguments: [0, 1, 2, 3])
    func executeThenUndoRestoresState(caseIndex: Int) {
        let original = session
        let set = exercise.sets[0]
        var completed = set
        completed.isCompleted = true
        let commands: [any SessionCommand] = [
            AddSetCommand(itemID: exercise.id, set: LoggedSet()),
            RemoveSetCommand(itemID: exercise.id, set: set, index: 0),
            ReplaceSetCommand(itemID: exercise.id, before: set, after: completed),
            RemoveItemCommand(item: .exercise(exercise), index: 0),
        ]
        let command = commands[caseIndex]

        var state = original
        command.execute(on: &state)
        #expect(state != original)
        command.undo(on: &state)
        #expect(state == original)
    }

    @Test func addItemsUndoRemovesOnlyAdded() {
        var state = session
        let added = SessionItem.exercise(loggedBench([(40, 10)]))
        let command = AddItemsCommand(items: [added])
        command.execute(on: &state)
        #expect(state.items.count == 2)
        command.undo(on: &state)
        #expect(state.items.map(\.id) == [exercise.id])
    }
}

@Suite("ProgressAnalyzer")
struct AnalyzerTests {
    let analyzer = ProgressAnalyzer(sessions: [
        finishedSession(day: 10, [loggedBench([(70, 5)])]),
        finishedSession(day: 1, [loggedBench([(60, 8), (60, 6)])]),
        TrainingSession(name: "Активне", startedAt: day(20), items: [.exercise(loggedBench([(200, 1)]))]),
    ])

    @Test func ignoresUnfinishedAndSortsChronologically() {
        let entries = analyzer.entries(for: "bench-press")
        #expect(entries.map(\.date) == [day(1), day(10)])
    }

    @Test func lastSetsRespectsDate() {
        #expect(analyzer.lastSets(for: "bench-press") == [SetValues(weight: 70, reps: 5)])
        #expect(analyzer.lastSets(for: "bench-press", before: day(5))?.count == 2)
        #expect(analyzer.lastSets(for: "squat") == nil)
    }

    @Test func records() {
        let records = analyzer.records(for: "bench-press")
        #expect(records.sessionCount == 2)
        #expect(records.heaviestWeight == 70)
        #expect(records.bestSetVolume == 480)
        #expect(records.bestScore == OneRepMax.epley(weight: 70, reps: 5))
    }

    @Test func personalRecordsOnlyWhenBeatingHistory() {
        let better = finishedSession(day: 15, [loggedBench([(75, 5)])])
        let titles = analyzer.personalRecords(in: better).map(\.title)
        #expect(titles.contains("Найбільша вага"))
        #expect(titles.contains("1ПМ (оцінка)"))

        let worse = finishedSession(day: 15, [loggedBench([(50, 5)])])
        #expect(analyzer.personalRecords(in: worse).isEmpty)

        // Перша в історії вправа — без «рекорду».
        let first = finishedSession(day: 0, [loggedBench([(100, 5)])])
        #expect(analyzer.personalRecords(in: first).isEmpty)
    }

    @Test func weeklyStatsCoversRequestedWeeks() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let stats = analyzer.weeklyStats(weeks: 3, now: day(12), calendar: calendar)
        #expect(stats.count == 3)
        #expect(stats.reduce(0) { $0 + $1.sessionCount } == 2)
        #expect(stats.map(\.weekStart) == stats.map(\.weekStart).sorted())
    }
}

@Suite("TrainingRecorder")
struct RecorderTests {
    let clock = ManualTimeSource()
    let history: TrainingHistory
    let workouts = WorkoutLibrary(repository: InMemoryRepository())
    let recorder: TrainingRecorder

    init() {
        history = TrainingHistory(repository: InMemoryRepository([
            finishedSession(day: -7, [loggedBench([(57.5, 8), (57.5, 8)])]),
        ]))
        let exercises = ExerciseLibrary(custom: DocumentStore(repository: InMemoryRepository()))
        recorder = TrainingRecorder(history: history, exercises: exercises, workouts: workouts, restTimer: RestTimer(clock: clock), clock: clock)
    }

    private var benchID: UUID { recorder.session!.exercises[0].id }

    @Test func startFromProgramUsesPlanAndPrevious() {
        let tabata = workouts.create(from: .tabata)
        let program = Program(name: "Push", items: [
            .lift("bench-press", sets: 3, reps: 8),          // вага не вказана → з минулого разу
            .lift("unknown-exercise", sets: 3, reps: 8),     // невідома вправа пропускається
            .intervals(IntervalReference(workoutID: tabata.id)),
        ])
        recorder.start(program)

        let session = try! #require(recorder.session)
        #expect(recorder.isPresented)
        #expect(session.items.count == 2)
        #expect(session.exercises[0].sets.map(\.target) == Array(repeating: SetValues(weight: 57.5, reps: 8), count: 3))
        #expect(session.intervals.first?.duration == tabata.totalDuration)
    }

    @Test func toggleFillsFromTargetStartsRestAndUndoes() {
        recorder.start(Program(name: "P", items: [.lift("bench-press", sets: 1, reps: 8, weight: 60, rest: 90)]))
        let setID = recorder.session!.exercises[0].sets[0].id

        #expect(recorder.toggleSet(setID, in: benchID))
        let set = recorder.session!.exercises[0].sets[0]
        #expect(set.isCompleted)
        #expect(set.values == SetValues(weight: 60, reps: 8))
        #expect(recorder.restTimer.isActive)
        #expect(recorder.restTimer.remaining == 90)

        recorder.undo()
        #expect(recorder.session!.exercises[0].sets[0].isCompleted == false)
        #expect(recorder.session!.exercises[0].sets[0].values.isEmpty)
    }

    @Test func cannotCompleteEmptySet() {
        recorder.startEmpty()
        recorder.addExercises([ExerciseCatalog.byID["squat"]!])
        let exercise = recorder.session!.exercises[0]
        #expect(!recorder.toggleSet(exercise.sets[0].id, in: exercise.id))
    }

    @Test func restTimerCountsDownAndAdjusts() {
        let timer = recorder.restTimer
        timer.start(seconds: 60)
        clock.advance(20)
        timer.tick()
        #expect(timer.remaining == 40)
        timer.adjust(by: 15)
        #expect(timer.remaining == 55)
        clock.advance(56)
        timer.tick()
        #expect(!timer.isActive)
    }

    @Test func finishSavesOnlyCompletedWorkAndDetectsRecords() {
        recorder.start(Program(name: "Push", items: [.lift("bench-press", sets: 3, reps: 8, weight: 60)]))
        let exercise = recorder.session!.exercises[0]
        recorder.toggleSet(exercise.sets[0].id, in: exercise.id)
        recorder.toggleSet(exercise.sets[1].id, in: exercise.id)
        clock.advance(3600)

        recorder.finish()

        #expect(recorder.session == nil)
        #expect(!recorder.isPresented)
        let saved = try! #require(history.items.first)
        #expect(saved.finishedAt != nil)
        #expect(saved.completedSetCount == 2)
        #expect(saved.exercises[0].sets.count == 2)
        let summary = try! #require(recorder.summary)
        #expect(summary.records.map(\.title).contains("Найбільша вага"))
    }

    @Test func removeItemAndUndo() {
        recorder.startEmpty()
        recorder.addExercises([ExerciseCatalog.byID["squat"]!, ExerciseCatalog.byID["leg-press"]!])
        let first = recorder.session!.items[0].id
        recorder.removeItem(first)
        #expect(recorder.session!.items.count == 1)
        recorder.undo()
        #expect(recorder.session!.items.first?.id == first)
    }
}

@Suite("Узагальнений репозиторій і сідер")
struct PersistenceTests {

    @Test func swiftDataRepositoryRoundTripPerKind() throws {
        let container = try ModelContainer(for: StoredDocument.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let programs = SwiftDataRepository<Program>(context: container.mainContext)
        let workouts = SwiftDataRepository<Workout>(context: container.mainContext)

        var program = ProgramTemplate.push.make()
        try programs.save(program)
        try workouts.save(WorkoutTemplate.tabata.make())

        program.name = "Push v2"
        try programs.save(program)

        #expect(try programs.fetchAll().map(\.name) == ["Push v2"])
        #expect(try workouts.fetchAll().count == 1)

        try programs.delete(id: program.id)
        #expect(try programs.fetchAll().isEmpty)
        #expect(try workouts.fetchAll().count == 1)
    }

    @Test func exerciseLibraryMergesCustom() {
        let library = ExerciseLibrary(custom: DocumentStore(repository: InMemoryRepository()))
        let custom = Exercise.custom(name: "Pec Deck", muscle: .chest, equipment: .machine, tracking: .weightReps)
        library.addCustom(custom)

        #expect(library.exercise(id: custom.id)?.name == "Pec Deck")
        #expect(library.exercise(id: "bench-press") != nil)
        #expect(library.search("pec").map(\.id) == [custom.id])
        #expect(library.search("", muscle: .hamstrings).contains { $0.id == "lying-leg-curl" })

        library.delete(ExerciseCatalog.byID["squat"]!) // вбудовану видалити не можна
        #expect(library.exercise(id: "squat") != nil)
    }

    @Test func seederRunsOnce() throws {
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let workouts = WorkoutLibrary(repository: InMemoryRepository())
        let programs = ProgramLibrary(repository: InMemoryRepository())
        let history = TrainingHistory(repository: InMemoryRepository())
        let seeder = SampleDataSeeder(workouts: workouts, programs: programs, history: history)

        seeder.seedIfNeeded(defaults: defaults, now: day(100))
        #expect(workouts.items.count == 3)
        #expect(programs.items.count == ProgramTemplate.allCases.count)
        let expected = seeder.sampleHistory(programs: Array(programs.items.sorted { $0.createdAt > $1.createdAt }.prefix(3)), now: day(100)).count
        #expect(history.items.count == expected)
        #expect(expected > 25)
        #expect(history.items.allSatisfy { $0.finishedAt != nil && $0.startedAt < day(100) })
        let fullBody = try #require(programs.items.first { $0.name == ProgramTemplate.fullBody.title })
        #expect(fullBody.items.contains { if case .intervals = $0 { true } else { false } })

        programs.items.forEach(programs.delete)
        seeder.seedIfNeeded(defaults: defaults, now: day(100))
        #expect(programs.items.isEmpty)
    }
}
