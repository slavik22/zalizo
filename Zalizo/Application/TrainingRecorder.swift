import Foundation
import Observation

struct SessionSummary: Identifiable {
    let session: TrainingSession
    let records: [PersonalRecord]
    var id: UUID { session.id }
}

/// Веде активне тренування: старт з програми, підходи, скасування дій, завершення.
/// Усі зміни, які можна скасувати, проходять через команди (`SessionCommand`).
@Observable
final class TrainingRecorder {
    private(set) var session: TrainingSession?
    var isPresented = false
    var summary: SessionSummary?
    private(set) var undoStack: [any SessionCommand] = []
    let restTimer: RestTimer

    @ObservationIgnored private let history: TrainingHistory
    @ObservationIgnored private let exercises: ExerciseLibrary
    @ObservationIgnored private let workouts: WorkoutLibrary
    @ObservationIgnored private let clock: any TimeSource

    init(
        history: TrainingHistory,
        exercises: ExerciseLibrary,
        workouts: WorkoutLibrary,
        restTimer: RestTimer = RestTimer(),
        clock: any TimeSource = SystemTimeSource()
    ) {
        self.history = history
        self.exercises = exercises
        self.workouts = workouts
        self.restTimer = restTimer
        self.clock = clock
    }

    var analyzer: ProgressAnalyzer { ProgressAnalyzer(sessions: history.items) }
    var canUndo: Bool { !undoStack.isEmpty }

    // MARK: - Старт

    func start(_ program: Program) {
        guard session == nil else {
            isPresented = true
            return
        }
        let analyzer = analyzer
        let items: [SessionItem] = program.items.compactMap { item in
            switch item {
            case .exercise(let plan):
                guard let exercise = exercises.exercise(id: plan.exerciseID) else { return nil }
                let previous = analyzer.lastSets(for: exercise.id) ?? []
                let sets = plan.sets.enumerated().map { index, planned in
                    LoggedSet(target: planned.filled(from: previous[safe: index] ?? previous.last ?? SetValues()))
                }
                return .exercise(LoggedExercise(
                    exerciseID: exercise.id,
                    exerciseName: exercise.name,
                    tracking: exercise.tracking,
                    restSeconds: plan.restSeconds,
                    sets: sets.isEmpty ? [LoggedSet()] : sets
                ))
            case .intervals(let reference):
                guard let workout = workouts.item(id: reference.workoutID) else { return nil }
                return .intervals(LoggedIntervals(workoutID: workout.id, workoutName: workout.name, duration: workout.totalDuration))
            }
        }
        begin(TrainingSession(name: program.name, programID: program.id, startedAt: clock.now, items: items))
    }

    func startEmpty() {
        guard session == nil else {
            isPresented = true
            return
        }
        begin(TrainingSession(name: "Тренування", startedAt: clock.now))
    }

    private func begin(_ newSession: TrainingSession) {
        session = newSession
        undoStack = []
        isPresented = true
    }

    // MARK: - Команди

    func perform(_ command: any SessionCommand) {
        guard var current = session else { return }
        command.execute(on: &current)
        session = current
        undoStack.append(command)
    }

    func undo() {
        guard var current = session, let command = undoStack.popLast() else { return }
        command.undo(on: &current)
        session = current
    }

    func addExercises(_ list: [Exercise]) {
        guard !list.isEmpty else { return }
        let analyzer = analyzer
        let items = list.map { exercise -> SessionItem in
            let previous = analyzer.lastSets(for: exercise.id) ?? []
            let sets = previous.isEmpty ? [LoggedSet()] : previous.map { LoggedSet(target: $0) }
            return .exercise(LoggedExercise(exerciseID: exercise.id, exerciseName: exercise.name, tracking: exercise.tracking, sets: sets))
        }
        perform(AddItemsCommand(items: items))
    }

    func addIntervals(_ workout: Workout) {
        perform(AddItemsCommand(items: [
            .intervals(LoggedIntervals(workoutID: workout.id, workoutName: workout.name, duration: workout.totalDuration)),
        ]))
    }

    func removeItem(_ id: UUID) {
        guard let current = session, let index = current.items.firstIndex(where: { $0.id == id }) else { return }
        perform(RemoveItemCommand(item: current.items[index], index: index))
    }

    func addSet(to itemID: UUID) {
        guard let exercise = session?.exercise(id: itemID) else { return }
        let target = exercise.sets.last.map { $0.values.isEmpty ? $0.target : $0.values } ?? SetValues()
        perform(AddSetCommand(itemID: itemID, set: LoggedSet(target: target)))
    }

    func removeSet(_ setID: UUID, from itemID: UUID) {
        guard let exercise = session?.exercise(id: itemID),
              let index = exercise.sets.firstIndex(where: { $0.id == setID }) else { return }
        perform(RemoveSetCommand(itemID: itemID, set: exercise.sets[index], index: index))
    }

    /// Позначає підхід виконаним (порожні поля беруться з підказки) або знімає позначку.
    /// Повертає `false`, якщо даних недостатньо (наприклад, не вказано повтори).
    @discardableResult
    func toggleSet(_ setID: UUID, in itemID: UUID) -> Bool {
        guard let exercise = session?.exercise(id: itemID),
              let before = exercise.sets.first(where: { $0.id == setID }) else { return false }
        var after = before
        if before.isCompleted {
            after.isCompleted = false
        } else {
            let filled = before.values.filled(from: before.target)
            guard exercise.tracking.strategy.isComplete(filled) else { return false }
            after.values = filled
            after.isCompleted = true
        }
        perform(ReplaceSetCommand(itemID: itemID, before: before, after: after))
        if after.isCompleted {
            restTimer.start(seconds: TimeInterval(exercise.restSeconds))
        }
        return true
    }

    // MARK: - Прямі зміни (без undo: кожна введена цифра не має бути окремою командою)

    func updateValues(_ values: SetValues, set setID: UUID, in itemID: UUID) {
        modify { session in
            session.modifyExercise(itemID) { exercise in
                if let index = exercise.sets.firstIndex(where: { $0.id == setID }) {
                    exercise.sets[index].values = values
                }
            }
        }
    }

    func setRest(_ seconds: Int, for itemID: UUID) {
        modify { $0.modifyExercise(itemID) { $0.restSeconds = seconds } }
    }

    func markIntervalsCompleted(_ itemID: UUID) {
        modify { $0.modifyIntervals(itemID) { $0.isCompleted = true } }
    }

    private func modify(_ change: (inout TrainingSession) -> Void) {
        guard var current = session else { return }
        change(&current)
        session = current
    }

    // MARK: - Завершення

    /// Зберігає лише виконані підходи та інтервали, рахує нові рекорди.
    func finish() {
        guard var finished = session else { return }
        finished.finishedAt = clock.now
        finished.items = finished.items.compactMap { item in
            switch item {
            case .exercise(var exercise):
                exercise.sets = exercise.completedSets
                return exercise.sets.isEmpty ? nil : .exercise(exercise)
            case .intervals(let intervals):
                return intervals.isCompleted ? item : nil
            }
        }
        let records = analyzer.personalRecords(in: finished)
        history.save(finished)
        summary = SessionSummary(session: finished, records: records)
        reset()
    }

    func discard() {
        reset()
    }

    private func reset() {
        session = nil
        undoStack = []
        isPresented = false
        restTimer.stop()
    }
}
