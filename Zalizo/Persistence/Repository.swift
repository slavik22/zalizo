import Foundation
import SwiftData

/// Сутність, яку можна зберегти як документ.
protocol StorableDocument: Codable, Identifiable {
    static var documentKind: String { get }
    var sortDate: Date { get }
}

/// **Repository (узагальнений).** Один протокол з асоційованим типом для всіх сутностей:
/// інтервальних тренувань, програм, історії, власних вправ.
/// `any Repository<Program>` — екзистенційний тип з первинним асоційованим типом (Swift 5.7+).
protocol Repository<Entity> {
    associatedtype Entity: StorableDocument
    func fetchAll() throws -> [Entity]
    func save(_ entity: Entity) throws
    func delete(id: Entity.ID) throws
}

// MARK: - SwiftData

/// Усі агрегати зберігаються як JSON-документи в одній таблиці.
/// Окремими колонками — лише ключ, тип і дата для сортування.
@Model
final class StoredDocument {
    @Attribute(.unique) var key: String
    var kind: String
    var sortDate: Date
    var payload: Data

    init(key: String, kind: String, sortDate: Date, payload: Data) {
        self.key = key
        self.kind = kind
        self.sortDate = sortDate
        self.payload = payload
    }
}

final class SwiftDataRepository<Entity: StorableDocument>: Repository {
    private let context: ModelContext
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(context: ModelContext) {
        self.context = context
    }

    func fetchAll() throws -> [Entity] {
        let kind = Entity.documentKind
        let descriptor = FetchDescriptor<StoredDocument>(
            predicate: #Predicate { $0.kind == kind },
            sortBy: [SortDescriptor(\.sortDate, order: .reverse)]
        )
        return try context.fetch(descriptor).compactMap { try? decoder.decode(Entity.self, from: $0.payload) }
    }

    func save(_ entity: Entity) throws {
        let key = Self.key(for: entity.id)
        let payload = try encoder.encode(entity)
        if let existing = try stored(key: key) {
            existing.payload = payload
            existing.sortDate = entity.sortDate
        } else {
            context.insert(StoredDocument(key: key, kind: Entity.documentKind, sortDate: entity.sortDate, payload: payload))
        }
        try context.save()
    }

    func delete(id: Entity.ID) throws {
        if let existing = try stored(key: Self.key(for: id)) {
            context.delete(existing)
            try context.save()
        }
    }

    private static func key(for id: Entity.ID) -> String {
        "\(Entity.documentKind)/\(id)"
    }

    private func stored(key: String) throws -> StoredDocument? {
        var descriptor = FetchDescriptor<StoredDocument>(predicate: #Predicate { $0.key == key })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

// MARK: - In-memory (тести, Previews)

final class InMemoryRepository<Entity: StorableDocument>: Repository {
    private var storage: [Entity.ID: Entity]

    init(_ items: [Entity] = []) {
        storage = Dictionary(items.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
    }

    func fetchAll() throws -> [Entity] {
        storage.values.sorted { $0.sortDate > $1.sortDate }
    }

    func save(_ entity: Entity) throws { storage[entity.id] = entity }
    func delete(id: Entity.ID) throws { storage[id] = nil }
}

// MARK: - Conformances

extension Workout: @MainActor StorableDocument {
    static var documentKind: String { "workout" }
    var sortDate: Date { createdAt }
}

extension Program: @MainActor StorableDocument {
    static var documentKind: String { "program" }
    var sortDate: Date { createdAt }
}

extension TrainingSession: @MainActor StorableDocument {
    static var documentKind: String { "session" }
    var sortDate: Date { startedAt }
}

extension Exercise: @MainActor StorableDocument {
    static var documentKind: String { "exercise" }
    var sortDate: Date { createdAt }
}
