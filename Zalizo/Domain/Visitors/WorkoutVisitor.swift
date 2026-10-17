import Foundation

/// **Visitor.** Дозволяє додавати нові операції над деревом (розклад, експорт, статистика…)
/// без зміни класів вузлів — принцип відкритості/закритості (OCP).
protocol WorkoutVisitor {
    mutating func visit(_ interval: Interval)
    mutating func visit(_ block: RepeatBlock)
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

/// Розгортає дерево в плоский список: блок ×3 з [A, B] → A, B, A, B, A, B.
struct ScheduleBuilder: WorkoutVisitor {
    private(set) var schedule: [ScheduledInterval] = []
    private var cursor: TimeInterval = 0
    private var roundStack: [String] = []

    mutating func visit(_ interval: Interval) {
        guard interval.duration > 0 else { return }
        schedule.append(ScheduledInterval(
            index: schedule.count,
            interval: interval,
            startOffset: cursor,
            roundLabel: roundStack.last
        ))
        cursor += interval.duration
    }

    mutating func visit(_ block: RepeatBlock) {
        guard block.repetitions > 0 else { return }
        for round in 1...block.repetitions {
            roundStack.append("\(block.title) · раунд \(round)/\(block.repetitions)")
            block.children.forEach { $0.accept(&self) }
            roundStack.removeLast()
        }
    }
}

/// Друкує дерево з відступами — для кнопки «Поділитися».
struct TextExportVisitor: WorkoutVisitor {
    private(set) var lines: [String] = []
    private var depth = 0

    private var indent: String { String(repeating: "    ", count: depth) }

    mutating func visit(_ interval: Interval) {
        lines.append("\(indent)• \(interval.title) — \(DurationFormatter.string(from: interval.duration))")
    }

    mutating func visit(_ block: RepeatBlock) {
        lines.append("\(indent)↻ \(block.title) ×\(block.repetitions)")
        depth += 1
        block.children.forEach { $0.accept(&self) }
        depth -= 1
    }
}
