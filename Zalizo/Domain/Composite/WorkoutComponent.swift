import Foundation

/// Тип інтервалу. Колір і іконка — це відповідальність UI-шару (див. IntervalKind+UI.swift),
/// тому доменна модель не залежить від SwiftUI.
enum IntervalKind: String, Codable, CaseIterable, Sendable {
    case warmup, work, rest, cooldown

    var title: String {
        switch self {
        case .warmup: "Розминка"
        case .work: "Робота"
        case .rest: "Відпочинок"
        case .cooldown: "Заминка"
        }
    }
}

/// **Composite.** Спільний інтерфейс для листка (`Interval`) і контейнера (`RepeatBlock`).
/// Клієнтський код (UI, таймер, експорт) працює з будь-яким вузлом однаково,
/// не знаючи, чи це один інтервал, чи вкладене дерево блоків.
protocol WorkoutComponent {
    var id: UUID { get }
    var title: String { get }
    /// Загальна тривалість вузла разом з усіма повторами вкладених блоків.
    var totalDuration: TimeInterval { get }
    /// Скільки інтервалів реально буде виконано (з урахуванням повторів).
    var intervalCount: Int { get }
    /// **Visitor.** Подвійна диспетчеризація: вузол сам обирає потрібний метод відвідувача.
    func accept<V: WorkoutVisitor>(_ visitor: inout V)
}

/// Листок дерева — один відрізок часу.
struct Interval: WorkoutComponent, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var kind: IntervalKind
    var duration: TimeInterval

    var title: String { name.isEmpty ? kind.title : name }
    var totalDuration: TimeInterval { duration }
    var intervalCount: Int { 1 }

    func accept<V: WorkoutVisitor>(_ visitor: inout V) { visitor.visit(self) }
}

/// Контейнер — повторює свої дочірні вузли `repetitions` разів.
/// Дочірні вузли можуть бути як інтервалами, так і іншими блоками (рекурсія).
struct RepeatBlock: WorkoutComponent, Codable, Hashable, Sendable {
    var id = UUID()
    var name: String
    var repetitions: Int
    var children: [WorkoutNode]

    var title: String { name.isEmpty ? "Блок" : name }

    var totalDuration: TimeInterval {
        Double(repetitions) * children.reduce(0) { $0 + $1.totalDuration }
    }

    var intervalCount: Int {
        repetitions * children.reduce(0) { $0 + $1.intervalCount }
    }

    func accept<V: WorkoutVisitor>(_ visitor: inout V) { visitor.visit(self) }
}

/// Вузол дерева. Замість ієрархії класів з наслідуванням (`class Block: Component`)
/// використовується `enum` з асоційованими значеннями — це value-типи, які
/// легко серіалізувати (Codable), порівнювати (Hashable) і безпечно передавати між потоками.
/// Компілятор гарантує, що `switch` обробляє всі варіанти.
enum WorkoutNode: WorkoutComponent, Codable, Hashable, Sendable, Identifiable {
    case interval(Interval)
    case block(RepeatBlock)

    /// Доступ до вузла через спільний протокол — суть патерну Composite.
    var component: any WorkoutComponent {
        switch self {
        case .interval(let interval): interval
        case .block(let block): block
        }
    }

    var id: UUID { component.id }
    var title: String { component.title }
    var totalDuration: TimeInterval { component.totalDuration }
    var intervalCount: Int { component.intervalCount }

    func accept<V: WorkoutVisitor>(_ visitor: inout V) {
        switch self {
        case .interval(let interval): interval.accept(&visitor)
        case .block(let block): block.accept(&visitor)
        }
    }
}
