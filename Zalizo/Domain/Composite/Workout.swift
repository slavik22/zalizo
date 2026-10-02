import Foundation

/// Тренування — корінь дерева. Агрегат, який зберігається цілком.
struct Workout: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var name: String
    var steps: [WorkoutNode]
    var createdAt = Date()

    var totalDuration: TimeInterval { steps.reduce(0) { $0 + $1.totalDuration } }
    var intervalCount: Int { steps.reduce(0) { $0 + $1.intervalCount } }

    /// Розгортає дерево в лінійний розклад для таймера (через Visitor).
    func schedule() -> [ScheduledInterval] {
        var builder = ScheduleBuilder()
        steps.forEach { $0.accept(&builder) }
        return builder.schedule
    }

    /// Текстове представлення для «Поділитися» (через інший Visitor).
    func exportText() -> String {
        var exporter = TextExportVisitor()
        steps.forEach { $0.accept(&exporter) }
        return "\(name) — \(DurationFormatter.string(from: totalDuration))\n" + exporter.lines.joined(separator: "\n")
    }
}

// MARK: - Prototype

extension Workout {
    /// **Prototype.** Глибока копія з новими ідентифікаторами, щоб копію можна було
    /// редагувати незалежно від оригіналу.
    func duplicated(name newName: String? = nil) -> Workout {
        Workout(
            name: newName ?? "\(name) (копія)",
            steps: steps.map { $0.withNewIDs() },
            createdAt: Date()
        )
    }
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
