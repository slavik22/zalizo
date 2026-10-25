import Foundation
import Observation

/// Узагальнене спостережуване сховище (generic ViewModel) для будь-якої сутності.
/// Одна реалізація замість чотирьох майже однакових класів; специфічна поведінка —
/// в розширеннях з умовою `where Entity == …`.
@Observable
final class DocumentStore<Entity: StorableDocument> {
    private(set) var items: [Entity] = []
    var errorMessage: String?

    @ObservationIgnored private let repository: any Repository<Entity>

    init(repository: any Repository<Entity>) {
        self.repository = repository
        reload()
    }

    func reload() {
        perform { items = try repository.fetchAll() }
    }

    func item(id: Entity.ID) -> Entity? {
        items.first { $0.id == id }
    }

    func save(_ entity: Entity) {
        perform {
            try repository.save(entity)
            if let index = items.firstIndex(where: { $0.id == entity.id }) {
                items[index] = entity
            } else {
                items.append(entity)
                items.sort { $0.sortDate > $1.sortDate }
            }
        }
    }

    func delete(_ entity: Entity) {
        perform {
            try repository.delete(id: entity.id)
            items.removeAll { $0.id == entity.id }
        }
    }

    /// Змінює сутність і одразу зберігає (автозбереження в редакторах).
    func mutate(_ id: Entity.ID, _ change: (inout Entity) -> Void) {
        guard var entity = item(id: id) else { return }
        change(&entity)
        save(entity)
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

typealias WorkoutLibrary = DocumentStore<Workout>
typealias ProgramLibrary = DocumentStore<Program>
typealias TrainingHistory = DocumentStore<TrainingSession>

// MARK: - Інтервальні тренування

extension DocumentStore where Entity == Workout {
    var workouts: [Workout] { items }

    func workout(id: UUID) -> Workout? { item(id: id) }

    @discardableResult
    func create(from template: WorkoutTemplate? = nil) -> Workout {
        let workout = template?.make() ?? Workout(name: "Нове тренування", steps: [])
        save(workout)
        return workout
    }

    @discardableResult
    func duplicate(_ workout: Workout) -> Workout {
        let copy = workout.duplicated()
        save(copy)
        return copy
    }
}

// MARK: - Програми

extension DocumentStore where Entity == Program {
    @discardableResult
    func create(from template: ProgramTemplate? = nil, finisher: UUID? = nil) -> Program {
        var program = template?.make(finisher: finisher) ?? Program(name: "Нова програма")
        program.createdAt = Date()
        save(program)
        return program
    }
}
