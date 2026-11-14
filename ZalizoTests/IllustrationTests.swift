import CoreGraphics
import Foundation
import Testing
@testable import Zalizo

@Suite("Ілюстрації: скелет і патерни")
struct IllustrationTests {

    private func expectProportions(_ joints: Joints, _ label: String) {
        for side in [joints.near, joints.far] {
            #expect(abs(side.shoulder.distance(to: side.elbow) - Proportions.upperArm) < 0.01, "\(label): плече")
            #expect(abs(side.elbow.distance(to: side.hand) - Proportions.forearm) < 0.01, "\(label): передпліччя")
            #expect(abs(side.hip.distance(to: side.knee) - Proportions.thigh) < 0.01, "\(label): стегно")
            #expect(abs(side.knee.distance(to: side.ankle) - Proportions.shin) < 0.01, "\(label): гомілка")
        }
        #expect(abs(joints.pelvis.distance(to: joints.neck) - Proportions.torso) < 0.01, "\(label): тулуб")
    }

    @Test(arguments: MovementPattern.allCases)
    func limbLengthsArePreservedThroughoutMotion(pattern: MovementPattern) {
        let definition = pattern.definition
        for t in stride(from: 0.0, through: 1.0, by: 0.25) {
            let joints = definition.pose(at: t).joints()
            expectProportions(joints, "\(pattern.rawValue) t=\(t)")
            for point in joints.allPoints {
                #expect(point.x.isFinite && point.y.isFinite)
                #expect((-40...140).contains(point.x) && (-40...140).contains(point.y), "\(pattern.rawValue) виходить за межі")
            }
        }
    }

    @Test func inverseKinematicsReachesTarget() {
        let (elbow, hand) = LimbPose.r(20, 10, .right).solve(from: .zero, lengths: (15, 14))
        #expect(hand.distance(to: CGPoint(x: 20, y: 10)) < 0.01)
        #expect(abs(elbow.length - 15) < 0.01)
        // Недосяжна ціль — кінцівка випрямляється в її напрямку.
        let (_, far) = LimbPose.r(100, 0, .right).solve(from: .zero, lengths: (15, 14))
        #expect(abs(far.x - 29) < 0.01 && abs(far.y) < 0.01)
    }

    @Test func bendSideIsRespected() {
        let (right, _) = LimbPose.r(0, 20, .right).solve(from: .zero, lengths: (15, 14))
        let (left, _) = LimbPose.r(0, 20, .left).solve(from: .zero, lengths: (15, 14))
        #expect(right.x < 0)  // рух вниз: «праворуч» по ходу руху — це ліворуч на екрані
        #expect(left.x > 0)
    }

    @Test func feetStayPlantedInSquatAndDeadlift() {
        for pattern in [MovementPattern.squat, .deadlift, .romanianDeadlift, .kettlebellSwing] {
            let start = pattern.definition.pose(at: 0).joints().near.ankle
            let middle = pattern.definition.pose(at: 0.5).joints().near.ankle
            #expect(start.distance(to: middle) < 0.5, "\(pattern.rawValue): стопа ковзає")
        }
    }

    @Test func frontalViewIsSymmetric() {
        let joints = MovementPattern.lateralRaise.definition.pose(at: 0.7).joints()
        let center = joints.pelvis.x
        #expect(abs((joints.near.hand.x - center) + (joints.far.hand.x - center)) < 0.01)
        #expect(abs(joints.near.hand.y - joints.far.hand.y) < 0.01)
    }

    @Test func everyCatalogExerciseHasIllustration() {
        let byPattern = Dictionary(grouping: ExerciseCatalog.all) { ExerciseIllustration.make(for: $0).pattern }
        #expect(ExerciseIllustration.make(for: ExerciseCatalog.byID["bench-press"]!).pattern == .benchPress)
        #expect(ExerciseIllustration.make(for: ExerciseCatalog.byID["bench-press"]!).implement == .barbell)
        #expect(ExerciseIllustration.make(for: ExerciseCatalog.byID["incline-dumbbell-press"]!).implement == .dumbbell)
        #expect(ExerciseIllustration.make(for: ExerciseCatalog.byID["lying-leg-curl"]!).highlight == [.thigh])
        #expect(byPattern.count >= 30)
    }

    @Test func customExerciseFallsBackByMuscle() {
        let custom = Exercise.custom(name: "Pec Deck", muscle: .chest, equipment: .machine, tracking: .weightReps)
        let illustration = ExerciseIllustration.make(for: custom)
        #expect(illustration.pattern == .chestPressMachine)
        #expect(illustration.implement == .none)
    }
}
