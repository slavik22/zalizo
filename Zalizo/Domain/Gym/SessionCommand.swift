import Foundation

/// **Command.** Кожна дія над тренуванням — окремий об'єкт, який уміє виконатись і відкотитись.
/// Завдяки цьому кнопка «Скасувати» працює для будь-якої дії, а `TrainingRecorder`
/// не містить окремої логіки відкату для кожного випадку.
protocol SessionCommand {
    var title: String { get }
    func execute(on session: inout TrainingSession)
    func undo(on session: inout TrainingSession)
}

struct AddSetCommand: SessionCommand {
    let itemID: UUID
    let set: LoggedSet

    var title: String { "Додати підхід" }

    func execute(on session: inout TrainingSession) {
        session.modifyExercise(itemID) { $0.sets.append(set) }
    }

    func undo(on session: inout TrainingSession) {
        session.modifyExercise(itemID) { $0.sets.removeAll { $0.id == set.id } }
    }
}

struct RemoveSetCommand: SessionCommand {
    let itemID: UUID
    let set: LoggedSet
    let index: Int

    var title: String { "Видалити підхід" }

    func execute(on session: inout TrainingSession) {
        session.modifyExercise(itemID) { $0.sets.removeAll { $0.id == set.id } }
    }

    func undo(on session: inout TrainingSession) {
        session.modifyExercise(itemID) { $0.sets.insert(set, at: min(index, $0.sets.count)) }
    }
}

/// Заміна підходу «до» → «після» (позначка виконання разом з автозаповненням значень).
struct ReplaceSetCommand: SessionCommand {
    let itemID: UUID
    let before: LoggedSet
    let after: LoggedSet

    var title: String { after.isCompleted ? "Виконати підхід" : "Зняти позначку" }

    func execute(on session: inout TrainingSession) { replace(with: after, in: &session) }
    func undo(on session: inout TrainingSession) { replace(with: before, in: &session) }

    private func replace(with set: LoggedSet, in session: inout TrainingSession) {
        session.modifyExercise(itemID) { exercise in
            if let index = exercise.sets.firstIndex(where: { $0.id == set.id }) {
                exercise.sets[index] = set
            }
        }
    }
}

struct AddItemsCommand: SessionCommand {
    let items: [SessionItem]

    var title: String { "Додати вправи" }

    func execute(on session: inout TrainingSession) {
        session.items.append(contentsOf: items)
    }

    func undo(on session: inout TrainingSession) {
        let ids = Set(items.map(\.id))
        session.items.removeAll { ids.contains($0.id) }
    }
}

struct RemoveItemCommand: SessionCommand {
    let item: SessionItem
    let index: Int

    var title: String { "Видалити вправу" }

    func execute(on session: inout TrainingSession) {
        session.items.removeAll { $0.id == item.id }
    }

    func undo(on session: inout TrainingSession) {
        session.items.insert(item, at: min(index, session.items.count))
    }
}
