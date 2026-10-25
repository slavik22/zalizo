import Foundation
import Observation

/// **Facade.** Об'єднує вбудований каталог і власні вправи користувача за одним інтерфейсом.
/// Решта застосунку не знає, звідки береться вправа.
@Observable
final class ExerciseLibrary {
    @ObservationIgnored private let custom: DocumentStore<Exercise>

    init(custom: DocumentStore<Exercise>) {
        self.custom = custom
    }

    var all: [Exercise] {
        (ExerciseCatalog.all + custom.items)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    func exercise(id: String) -> Exercise? {
        ExerciseCatalog.byID[id] ?? custom.item(id: id)
    }

    func search(_ query: String, muscle: MuscleGroup? = nil) -> [Exercise] {
        all.filter { exercise in
            (muscle == nil || exercise.muscle == muscle)
                && (query.isEmpty || exercise.name.localizedCaseInsensitiveContains(query))
        }
    }

    func addCustom(_ exercise: Exercise) {
        custom.save(exercise)
    }

    func delete(_ exercise: Exercise) {
        guard exercise.isCustom else { return }
        custom.delete(exercise)
    }
}
