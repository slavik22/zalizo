import Foundation

/// **Factory.** Створює готові тренування за шаблоном. Клієнт обирає лише тип,
/// а знання про структуру (скільки раундів, які інтервали) інкапсульоване тут.
enum WorkoutTemplate: String, CaseIterable, Identifiable {
    case demo, tabata, hiit, emom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .demo: "Демо (30 с)"
        case .tabata: "Табата"
        case .hiit: "HIIT коло"
        case .emom: "EMOM 10 хв"
        }
    }

    var subtitle: String {
        switch self {
        case .demo: "Короткий приклад для перевірки таймера"
        case .tabata: "8 × (20 с робота / 10 с відпочинок)"
        case .hiit: "3 кола по 3 вправи, вкладені блоки"
        case .emom: "Щохвилини: 40 с робота / 20 с відпочинок"
        }
    }

    func make() -> Workout {
        switch self {
        case .demo:
            Workout(name: "Демо", steps: [
                .block(RepeatBlock(name: "Раунди", repetitions: 3, children: [
                    work("Вправа", 6),
                    rest(4),
                ])),
            ])

        case .tabata:
            Workout(name: "Табата", steps: [
                warmup(60),
                .block(RepeatBlock(name: "Табата", repetitions: 8, children: [
                    work("Робота", 20),
                    rest(10),
                ])),
                cooldown(60),
            ])

        case .hiit:
            Workout(name: "HIIT коло", steps: [
                warmup(180),
                .block(RepeatBlock(name: "Коло", repetitions: 3, children: [
                    work("Присідання", 40), rest(20),
                    work("Віджимання", 40), rest(20),
                    work("Берпі", 40), rest(20),
                    .interval(Interval(name: "Відпочинок між колами", kind: .rest, duration: 60)),
                ])),
                cooldown(120),
            ])

        case .emom:
            Workout(name: "EMOM 10 хв", steps: [
                .block(RepeatBlock(name: "Хвилина", repetitions: 10, children: [
                    work("Вправа", 40),
                    rest(20),
                ])),
            ])
        }
    }

    // MARK: - Helpers

    private func work(_ name: String, _ seconds: TimeInterval) -> WorkoutNode {
        .interval(Interval(name: name, kind: .work, duration: seconds))
    }

    private func rest(_ seconds: TimeInterval) -> WorkoutNode {
        .interval(Interval(name: "", kind: .rest, duration: seconds))
    }

    private func warmup(_ seconds: TimeInterval) -> WorkoutNode {
        .interval(Interval(name: "", kind: .warmup, duration: seconds))
    }

    private func cooldown(_ seconds: TimeInterval) -> WorkoutNode {
        .interval(Interval(name: "", kind: .cooldown, duration: seconds))
    }
}
