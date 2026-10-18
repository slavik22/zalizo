import Foundation

enum MuscleGroup: String, Codable, CaseIterable, Identifiable, Sendable {
    case chest, back, shoulders, biceps, triceps, forearms, quads, hamstrings, glutes, calves, core, cardio, fullBody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chest: "Груди"
        case .back: "Спина"
        case .shoulders: "Плечі"
        case .biceps: "Біцепс"
        case .triceps: "Трицепс"
        case .forearms: "Передпліччя"
        case .quads: "Квадрицепс"
        case .hamstrings: "Біцепс стегна"
        case .glutes: "Сідниці"
        case .calves: "Литки"
        case .core: "Прес"
        case .cardio: "Кардіо"
        case .fullBody: "Все тіло"
        }
    }
}

enum Equipment: String, Codable, CaseIterable, Identifiable, Sendable {
    case barbell, dumbbell, machine, cable, bodyweight, kettlebell, band, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .barbell: "Штанга"
        case .dumbbell: "Гантелі"
        case .machine: "Тренажер"
        case .cable: "Блок"
        case .bodyweight: "Власна вага"
        case .kettlebell: "Гиря"
        case .band: "Резинка"
        case .other: "Інше"
        }
    }
}

/// Що саме записуємо в підході. Поведінка для кожного типу — в стратегіях (Tracking.swift).
enum TrackingType: String, Codable, CaseIterable, Identifiable, Sendable {
    case weightReps, reps, duration

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weightReps: "Вага × повтори"
        case .reps: "Лише повтори"
        case .duration: "Час"
        }
    }
}

struct Exercise: Codable, Hashable, Identifiable, Sendable {
    /// Для вбудованих вправ — стабільний slug ("bench-press"), щоб історія не губилась між версіями.
    var id: String
    var name: String
    var muscle: MuscleGroup
    var equipment: Equipment
    var tracking: TrackingType
    var isCustom: Bool = false
    var createdAt: Date = .distantPast

    static func custom(name: String, muscle: MuscleGroup, equipment: Equipment, tracking: TrackingType) -> Exercise {
        Exercise(
            id: "custom-\(UUID().uuidString)",
            name: name,
            muscle: muscle,
            equipment: equipment,
            tracking: tracking,
            isCustom: true,
            createdAt: Date()
        )
    }
}

/// Вбудований каталог вправ.
enum ExerciseCatalog {
    static let all: [Exercise] = [
        // Груди
        make("bench-press", "Bench Press", .chest, .barbell),
        make("incline-bench-press", "Incline Bench Press", .chest, .barbell),
        make("incline-dumbbell-press", "Incline Dumbbell Press", .chest, .dumbbell),
        make("dumbbell-bench-press", "Dumbbell Bench Press", .chest, .dumbbell),
        make("dumbbell-fly", "Dumbbell Fly", .chest, .dumbbell),
        make("cable-crossover", "Cable Crossover", .chest, .cable),
        make("chest-press-machine", "Chest Press (Machine)", .chest, .machine),
        make("push-up", "Push Up", .chest, .bodyweight, .reps),
        // Спина
        make("deadlift", "Deadlift", .back, .barbell),
        make("barbell-row", "Bent Over Row", .back, .barbell),
        make("pull-up", "Pull Up", .back, .bodyweight, .reps),
        make("lat-pulldown", "Lat Pulldown", .back, .cable),
        make("seated-cable-row", "Seated Cable Row", .back, .cable),
        make("dumbbell-row", "Dumbbell Row", .back, .dumbbell),
        make("t-bar-row", "T-Bar Row", .back, .machine),
        // Плечі
        make("overhead-press", "Overhead Press", .shoulders, .barbell),
        make("dumbbell-shoulder-press", "Dumbbell Shoulder Press", .shoulders, .dumbbell),
        make("lateral-raise", "Lateral Raise", .shoulders, .dumbbell),
        make("face-pull", "Face Pull", .shoulders, .cable),
        make("rear-delt-fly", "Rear Delt Fly (Machine)", .shoulders, .machine),
        // Руки
        make("barbell-curl", "Barbell Curl", .biceps, .barbell),
        make("dumbbell-curl", "Dumbbell Curl", .biceps, .dumbbell),
        make("hammer-curl", "Hammer Curl", .biceps, .dumbbell),
        make("preacher-curl", "Preacher Curl", .biceps, .machine),
        make("triceps-pushdown", "Triceps Pushdown", .triceps, .cable),
        make("skull-crusher", "Skull Crusher", .triceps, .barbell),
        make("overhead-triceps-extension", "Overhead Triceps Extension", .triceps, .dumbbell),
        make("dips", "Dips", .triceps, .bodyweight, .reps),
        make("wrist-curl", "Wrist Curl", .forearms, .dumbbell),
        // Ноги
        make("squat", "Squat", .quads, .barbell),
        make("front-squat", "Front Squat", .quads, .barbell),
        make("leg-press", "Leg Press", .quads, .machine),
        make("leg-extension", "Leg Extension", .quads, .machine),
        make("bulgarian-split-squat", "Bulgarian Split Squat", .quads, .dumbbell),
        make("romanian-deadlift", "Romanian Deadlift", .hamstrings, .barbell),
        make("lying-leg-curl", "Lying Leg Curl", .hamstrings, .machine),
        make("seated-leg-curl", "Seated Leg Curl", .hamstrings, .machine),
        make("hip-thrust", "Hip Thrust", .glutes, .barbell),
        make("standing-calf-raise", "Standing Calf Raise", .calves, .machine),
        // Прес і кардіо
        make("plank", "Plank", .core, .bodyweight, .duration),
        make("hanging-leg-raise", "Hanging Leg Raise", .core, .bodyweight, .reps),
        make("cable-crunch", "Cable Crunch", .core, .cable),
        make("treadmill", "Treadmill", .cardio, .machine, .duration),
        make("rowing-machine", "Rowing Machine", .cardio, .machine, .duration),
        make("kettlebell-swing", "Kettlebell Swing", .fullBody, .kettlebell),
    ]

    static let byID: [String: Exercise] = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })

    private static func make(
        _ id: String, _ name: String, _ muscle: MuscleGroup, _ equipment: Equipment,
        _ tracking: TrackingType = .weightReps
    ) -> Exercise {
        Exercise(id: id, name: name, muscle: muscle, equipment: equipment, tracking: tracking)
    }
}
