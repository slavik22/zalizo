import Foundation

/// Тренування — корінь дерева. Агрегат, який зберігається цілком.
struct Workout: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var steps: [WorkoutNode]
    var createdAt = Date()

    var totalDuration: TimeInterval { steps.reduce(0) { $0 + $1.totalDuration } }
    var intervalCount: Int { steps.reduce(0) { $0 + $1.intervalCount } }

    /// Розгортає дерево в лінійний розклад для таймера:
    /// блок ×3 з [A, B] → A, B, A, B, A, B.
    func schedule() -> [ScheduledInterval] {
        var result: [ScheduledInterval] = []
        var cursor: TimeInterval = 0

        func unroll(_ nodes: [WorkoutNode], roundLabel: String?) {
            for node in nodes {
                switch node {
                case .interval(let interval):
                    guard interval.duration > 0 else { continue }
                    result.append(ScheduledInterval(index: result.count, interval: interval, startOffset: cursor, roundLabel: roundLabel))
                    cursor += interval.duration
                case .block(let block):
                    guard block.repetitions > 0 else { continue }
                    for round in 1...block.repetitions {
                        unroll(block.children, roundLabel: "\(block.title) · раунд \(round)/\(block.repetitions)")
                    }
                }
            }
        }

        unroll(steps, roundLabel: nil)
        return result
    }

    /// Текстове представлення з відступами для «Поділитися».
    func exportText() -> String {
        func lines(_ nodes: [WorkoutNode], depth: Int) -> [String] {
            let indent = String(repeating: "    ", count: depth)
            return nodes.flatMap { node -> [String] in
                switch node {
                case .interval(let interval):
                    ["\(indent)• \(interval.title) — \(DurationFormatter.string(from: interval.duration))"]
                case .block(let block):
                    ["\(indent)↻ \(block.title) ×\(block.repetitions)"] + lines(block.children, depth: depth + 1)
                }
            }
        }
        return "\(name) — \(DurationFormatter.string(from: totalDuration))\n" + lines(steps, depth: 0).joined(separator: "\n")
    }

    /// Копія з новими ідентифікаторами, щоб її можна було редагувати незалежно від оригіналу.
    func duplicated(name newName: String? = nil) -> Workout {
        Workout(
            name: newName ?? "\(name) (копія)",
            steps: steps.map { $0.withNewIDs() },
            createdAt: Date()
        )
    }
}

/// Один пункт лінійного розкладу, який виконує таймер.
struct ScheduledInterval: Hashable, Sendable {
    let index: Int
    let interval: Interval
    /// Секунда від початку тренування, коли інтервал стартує.
    let startOffset: TimeInterval
    /// Наприклад, «Табата · раунд 3/8». `nil`, якщо інтервал поза блоками.
    let roundLabel: String?

    var endOffset: TimeInterval { startOffset + interval.duration }
}

extension WorkoutNode {
    func withNewIDs() -> WorkoutNode {
        switch self {
        case .interval(var interval):
            interval.id = UUID()
            return .interval(interval)
        case .block(var block):
            block.id = UUID()
            block.children = block.children.map { $0.withNewIDs() }
            return .block(block)
        }
    }
}
