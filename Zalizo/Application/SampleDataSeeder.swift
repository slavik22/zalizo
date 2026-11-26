import Foundation

/// Під час першого запуску заповнює застосунок прикладами: інтервальні таймери, програми
/// і 12 тижнів історії з поступовим прогресом, щоб графіки й рекорди було видно одразу.
struct SampleDataSeeder {
    let workouts: WorkoutLibrary
    let programs: ProgramLibrary
    let history: TrainingHistory
    var calendar = Calendar.current

    static let defaultsKey = "didSeedSampleData.v3"

    func seedIfNeeded(defaults: UserDefaults = .standard, now: Date = Date()) {
        guard !defaults.bool(forKey: Self.defaultsKey) else { return }
        defaults.set(true, forKey: Self.defaultsKey)

        if workouts.items.isEmpty {
            for template in [WorkoutTemplate.demo, .tabata, .hiit] {
                workouts.create(from: template)
            }
        }

        if programs.items.isEmpty {
            let finisher = workouts.items.first { $0.name == WorkoutTemplate.tabata.make().name }?.id
            for (offset, template) in ProgramTemplate.allCases.enumerated() {
                var program = template.make(finisher: finisher)
                program.createdAt = now.addingTimeInterval(-Double(offset))
                programs.save(program)
            }
        }

        if history.items.isEmpty {
            let rotation = programs.items.sorted { $0.createdAt > $1.createdAt }.prefix(3)
            sampleHistory(programs: Array(rotation), now: now).forEach(history.save)
        }
    }

    /// Push/Pull/Legs до трьох разів на тиждень (деякі дні пропущено),
    /// вага зростає з 70% до ~97% від плану.
    func sampleHistory(programs: [Program], now: Date, weeks: Int = 12) -> [TrainingSession] {
        var sessions: [TrainingSession] = []
        for week in 0..<weeks {
            let factor = 0.70 + 0.27 * Double(week) / Double(max(weeks - 1, 1))
            for (day, program) in programs.enumerated() where (week * 3 + day) % 7 != 4 {
                let daysAgo = (weeks - 1 - week) * 7 + (6 - day * 2)
                guard let date = calendar.date(byAdding: .day, value: -daysAgo, to: now),
                      let start = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: date) else { continue }

                let items: [SessionItem] = program.plannedExercises.compactMap { plan in
                    guard let exercise = ExerciseCatalog.byID[plan.exerciseID] else { return nil }
                    let sets = plan.sets.map { planned in
                        var values = planned
                        values.weight = planned.weight.map { ($0 * factor / 2.5).rounded() * 2.5 }
                        return LoggedSet(values: values, isCompleted: true)
                    }
                    return .exercise(LoggedExercise(
                        exerciseID: exercise.id,
                        exerciseName: exercise.name,
                        tracking: exercise.tracking,
                        restSeconds: plan.restSeconds,
                        sets: sets
                    ))
                }
                sessions.append(TrainingSession(
                    name: program.name,
                    programID: program.id,
                    startedAt: start,
                    finishedAt: start.addingTimeInterval(TimeInterval(50 + day * 5) * 60),
                    items: items
                ))
            }
        }
        return sessions
    }
}
