import Foundation

/// Опис ілюстрації вправи: що за рух, з яким снарядом і які м'язи підсвітити.
/// Чисті дані — рендерер у UI-шарі перетворює їх на картинку.
struct ExerciseIllustration: Equatable {
    let pattern: MovementPattern
    let implement: Implement
    let highlight: Set<BodySegment>
    let muscle: MuscleGroup

    /// **Factory Method.** Підбирає ілюстрацію для будь-якої вправи, зокрема власної:
    /// для невідомих вправ патерн обирається за групою м'язів.
    static func make(for exercise: Exercise) -> ExerciseIllustration {
        ExerciseIllustration(
            pattern: patternsByID[exercise.id] ?? fallbackPattern(for: exercise.muscle),
            implement: implementOverrides[exercise.id] ?? Implement(exercise.equipment),
            highlight: segments(for: exercise.muscle),
            muscle: exercise.muscle
        )
    }

    static func segments(for muscle: MuscleGroup) -> Set<BodySegment> {
        switch muscle {
        case .chest, .back, .core: [.torso]
        case .shoulders, .biceps, .triceps: [.upperArm]
        case .forearms: [.forearm]
        case .quads, .hamstrings, .glutes: [.thigh]
        case .calves: [.shin]
        case .cardio, .fullBody: Set(BodySegment.allCases)
        }
    }

    static func fallbackPattern(for muscle: MuscleGroup) -> MovementPattern {
        switch muscle {
        case .chest: .chestPressMachine
        case .back: .row
        case .shoulders: .overheadPress
        case .biceps: .curl
        case .triceps: .pushdown
        case .forearms: .wristCurl
        case .quads: .squat
        case .hamstrings: .lyingLegCurl
        case .glutes: .hipThrust
        case .calves: .calfRaise
        case .core: .plank
        case .cardio: .run
        case .fullBody: .kettlebellSwing
        }
    }

    private static let implementOverrides: [String: Implement] = [
        "preacher-curl": .barbell,
    ]

    private static let patternsByID: [String: MovementPattern] = [
        "bench-press": .benchPress,
        "incline-bench-press": .inclinePress,
        "incline-dumbbell-press": .inclinePress,
        "dumbbell-bench-press": .benchPress,
        "dumbbell-fly": .fly,
        "cable-crossover": .cableCrossover,
        "chest-press-machine": .chestPressMachine,
        "push-up": .pushUp,
        "deadlift": .deadlift,
        "barbell-row": .row,
        "pull-up": .pullUp,
        "lat-pulldown": .latPulldown,
        "seated-cable-row": .seatedRow,
        "dumbbell-row": .row,
        "t-bar-row": .row,
        "overhead-press": .overheadPress,
        "dumbbell-shoulder-press": .overheadPress,
        "lateral-raise": .lateralRaise,
        "face-pull": .facePull,
        "rear-delt-fly": .reverseFly,
        "barbell-curl": .curl,
        "dumbbell-curl": .curl,
        "hammer-curl": .curl,
        "preacher-curl": .preacherCurl,
        "triceps-pushdown": .pushdown,
        "skull-crusher": .skullCrusher,
        "overhead-triceps-extension": .overheadExtension,
        "dips": .dips,
        "wrist-curl": .wristCurl,
        "squat": .squat,
        "front-squat": .squat,
        "leg-press": .legPress,
        "leg-extension": .legExtension,
        "bulgarian-split-squat": .splitSquat,
        "romanian-deadlift": .romanianDeadlift,
        "lying-leg-curl": .lyingLegCurl,
        "seated-leg-curl": .seatedLegCurl,
        "hip-thrust": .hipThrust,
        "standing-calf-raise": .calfRaise,
        "plank": .plank,
        "hanging-leg-raise": .hangingLegRaise,
        "cable-crunch": .cableCrunch,
        "treadmill": .run,
        "rowing-machine": .rower,
        "kettlebell-swing": .kettlebellSwing,
    ]
}
