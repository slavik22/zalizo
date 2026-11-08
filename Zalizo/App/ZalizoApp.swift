import SwiftData
import SwiftUI

/// Composition Root: тут створюються всі залежності, далі вони передаються вниз через environment.
/// Жоден екран не створює собі сховище чи сервіс сам — це полегшує тестування і заміну реалізацій.
@main
struct ZalizoApp: App {
    @State private var workouts: WorkoutLibrary
    @State private var programs: ProgramLibrary
    @State private var history: TrainingHistory
    @State private var exercises: ExerciseLibrary
    @State private var recorder: TrainingRecorder
    private let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: StoredDocument.self, configurations: ModelConfiguration("Zalizo"))
        } catch {
            fatalError("Не вдалося відкрити сховище: \(error)")
        }
        let context = container.mainContext

        let workouts = WorkoutLibrary(repository: SwiftDataRepository<Workout>(context: context))
        let programs = ProgramLibrary(repository: SwiftDataRepository<Program>(context: context))
        let history = TrainingHistory(repository: SwiftDataRepository<TrainingSession>(context: context))
        let exercises = ExerciseLibrary(custom: DocumentStore(repository: SwiftDataRepository<Exercise>(context: context)))

        SampleDataSeeder(workouts: workouts, programs: programs, history: history).seedIfNeeded()

        _workouts = State(initialValue: workouts)
        _programs = State(initialValue: programs)
        _history = State(initialValue: history)
        _exercises = State(initialValue: exercises)
        _recorder = State(initialValue: TrainingRecorder(history: history, exercises: exercises, workouts: workouts))
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.locale, Locale(identifier: "uk_UA"))
                .environment(workouts)
                .environment(programs)
                .environment(history)
                .environment(exercises)
                .environment(recorder)
        }
    }
}
