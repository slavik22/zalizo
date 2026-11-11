import CoreGraphics
import Foundation

// MARK: - Реквізит (лавки, блоки, тренажери)

enum PropShape: Equatable {
    /// Статична лінія (рама, перекладина, лавка збоку).
    case segment(CGPoint, CGPoint, width: Double)
    /// Статичний прямокутник (сидіння, лавка, стек ваг).
    case block(CGRect)
    /// Статичний круг (блок троса, маховик).
    case disc(CGPoint, radius: Double)
    /// Трос від суглоба до нерухомої точки — рухається разом з фігурою.
    case cable(from: JointRef, to: CGPoint)
    /// Подушка, прив'язана до суглоба (валик тренажера на щиколотці).
    case pad(at: JointRef, offset: CGPoint, size: CGSize)
    /// Платформа під кутом, прив'язана до суглоба (платформа жиму ногами).
    case plate(at: JointRef, offset: CGPoint, angle: Double, length: Double)
}

struct Prop: Equatable {
    var shape: PropShape
    /// Малювати поверх фігури (валики, подушки) чи позаду (лавки, рами).
    var front = false
}

/// Снаряд у руках. Береться з обладнання вправи, а не з патерну руху:
/// один патерн «жим лежачи» дає і жим штанги, і жим гантелей.
enum Implement: Equatable {
    case none, barbell, dumbbell, kettlebell

    init(_ equipment: Equipment) {
        switch equipment {
        case .barbell: self = .barbell
        case .dumbbell: self = .dumbbell
        case .kettlebell: self = .kettlebell
        default: self = .none
        }
    }
}

struct PatternDefinition {
    var start: Skeleton
    var end: Skeleton
    var props: [Prop] = []
    var floorY: Double? = 95
    var implementAnchor: JointRef = .hand
    var implementOffset: CGPoint = .zero
    /// Тривалість одного повтору анімації, с.
    var period: Double = 2.4

    func pose(at t: Double) -> Skeleton { .lerp(start, end, t) }
}

// MARK: - Патерни рухів

/// Патерн руху: дві ключові пози + реквізит. ~45 вправ каталогу зводяться до 37 патернів.
/// Додати нову вправу = вибрати патерн; новий патерн = дві пози, без змін у рендерері.
enum MovementPattern: String, CaseIterable {
    case benchPress, inclinePress, fly, chestPressMachine, pushUp, dips
    case deadlift, romanianDeadlift, row, pullUp, latPulldown, seatedRow
    case overheadPress, lateralRaise, cableCrossover, facePull, reverseFly
    case curl, preacherCurl, pushdown, skullCrusher, overheadExtension, wristCurl
    case squat, legPress, legExtension, lyingLegCurl, seatedLegCurl, splitSquat, hipThrust, calfRaise
    case plank, hangingLegRaise, cableCrunch, run, rower, kettlebellSwing

    var definition: PatternDefinition {
        switch self {
        // MARK: Груди
        case .benchPress:
            PatternDefinition(
                start: lying(arm: .r(34, 57, .right)),
                end: lying(arm: .r(32, 31, .right)),
                props: Base.flatBench
            )
        case .inclinePress:
            PatternDefinition(
                start: Skeleton(hip: p(60, 66), torso: 215, arm: .r(40.4, 48.6, .right), leg: .a(35, 90)),
                end: Skeleton(hip: p(60, 66), torso: 215, arm: .r(51.8, 25.5, .right), leg: .a(35, 90)),
                props: [seg(57, 70, 27.5, 49.5, w: 5), seg(50, 70.5, 66, 70.5, w: 5), seg(58, 73, 58, 95), seg(33, 53, 37, 95)]
            )
        case .fly:
            PatternDefinition(
                start: lying(arm: .r(37, 64, .right)),
                end: lying(arm: .r(33, 34, .right)),
                props: Base.flatBench
            )
        case .chestPressMachine:
            PatternDefinition(
                start: Base.sit(.r(46, 43, .right)),
                end: Base.sit(.r(70, 43, .right)),
                props: Base.seat + [Base.backrest(), Base.stack, pad(.hand, 0, 0, 3, 9)]
            )
        case .pushUp:
            PatternDefinition(
                start: Skeleton(hip: p(50.6, 78.7), torso: -25.1, arm: .r(80, 95, .right), leg: .r(18, 94, .right), foot: 100),
                end: Skeleton(hip: p(53.6, 88.6), torso: -8.7, arm: .r(80, 95, .right), leg: .r(18, 94, .right), foot: 100)
            )
        case .dips:
            PatternDefinition(
                start: Skeleton(hip: p(50, 58), torso: -80, arm: .r(55.2, 57.5, .right), leg: .a(100, 150)),
                end: Skeleton(hip: p(50, 68), torso: -80, arm: .r(55.2, 57.5, .right), leg: .a(100, 150)),
                props: [seg(42, 58.5, 72, 58.5, w: 3.5), seg(68, 58.5, 68, 95)]
            )

        // MARK: Спина
        case .deadlift:
            PatternDefinition(
                start: Skeleton(hip: p(37.8, 70.4), torso: -25, arm: .a(90, 90), leg: Base.leg),
                end: Base.stand(.a(90, 90), torso: -88)
            )
        case .romanianDeadlift:
            PatternDefinition(
                start: Base.stand(.a(90, 90), torso: -88),
                end: Base.hinge(.a(90, 90))
            )
        case .row:
            PatternDefinition(start: Base.hinge(.a(90, 90)), end: Base.hinge(.a(200, 90)))
        case .pullUp:
            PatternDefinition(
                start: Skeleton(hip: p(55, 65), torso: -90, arm: .r(55, 6, .right), leg: .a(80, 160)),
                end: Skeleton(hip: p(55.6, 47.9), torso: -95, arm: .r(55, 6, .right), leg: .a(80, 160)),
                props: [seg(32, 6, 78, 6)],
                floorY: nil
            )
        case .latPulldown:
            PatternDefinition(
                start: Base.sit(.r(47, 13, .right)),
                end: Base.sit(.r(47, 45, .right)),
                props: Base.seat + [
                    block(56, 63, 10, 3.5, front: true), cable(to: 47, 1),
                    disc(47, 1.5, 2.5), seg(47, 1.5, 76, 1.5), seg(76, 1.5, 76, 95),
                ]
            )
        case .seatedRow:
            PatternDefinition(
                start: Skeleton(hip: p(35, 75), torso: -70, arm: .r(74, 51, .right), leg: .r(68, 75, .left)),
                end: Skeleton(hip: p(35, 75), torso: -95, arm: .r(33, 50, .right), leg: .r(68, 75, .left)),
                props: [
                    block(22, 77.5, 24, 4), seg(34, 81.5, 34, 95), seg(72, 66, 72, 84, w: 4),
                    cable(to: 92, 60), disc(92, 60, 2.5), seg(92, 60, 92, 95),
                ]
            )

        // MARK: Плечі
        case .overheadPress:
            PatternDefinition(start: Base.stand(.r(55, 30, .right)), end: Base.stand(.r(51, 0, .right)))
        case .lateralRaise:
            PatternDefinition(start: Base.front(.a(80, 85)), end: Base.front(.a(-8, -4)))
        case .cableCrossover:
            PatternDefinition(
                start: Base.front(.a(-35, -15)),
                end: Base.front(.a(110, 120)),
                props: [
                    cable(to: 95, 8), cable(.farHand, to: 5, 8), disc(95, 8, 2.5), disc(5, 8, 2.5),
                    seg(95, 8, 95, 95), seg(5, 8, 5, 95),
                ]
            )
        case .facePull:
            PatternDefinition(
                start: Base.stand(.r(80, 24, .right)),
                end: Base.stand(.r(52, 21, .left)),
                props: [cable(to: 97, 24), disc(97, 24, 2.5), seg(97, 0, 97, 95)]
            )
        case .reverseFly:
            PatternDefinition(
                start: Base.front(.r(53, 42, .left)),
                end: Base.front(.r(86, 30, .left)),
                props: [pad(.hand, 0, 0, 3, 8), pad(.farHand, 0, 0, 3, 8)]
            )

        // MARK: Руки
        case .curl:
            PatternDefinition(start: Base.stand(.a(78, 85)), end: Base.stand(.a(78, -100)))
        case .preacherCurl:
            PatternDefinition(
                start: Base.sit(.a(45, 50), torso: -80),
                end: Base.sit(.a(45, -100), torso: -80),
                props: Base.seat + [seg(45, 45, 61, 61, w: 5), seg(56, 58, 56, 95)]
            )
        case .pushdown:
            PatternDefinition(
                start: Base.stand(.a(95, -60), torso: -85),
                end: Base.stand(.a(95, 85), torso: -85),
                props: [cable(to: 66, 1.5), disc(66, 1.5, 2.5), seg(66, 1.5, 80, 1.5), seg(80, 1.5, 80, 95)]
            )
        case .skullCrusher:
            PatternDefinition(
                start: lying(arm: .a(-100, 160)),
                end: lying(arm: .a(-100, 270)),
                props: Base.flatBench
            )
        case .overheadExtension:
            PatternDefinition(start: Base.stand(.a(-95, 100)), end: Base.stand(.a(-95, 270)))
        case .wristCurl:
            PatternDefinition(
                start: Base.sit(.a(120, 20), torso: -40),
                end: Base.sit(.a(120, -15), torso: -40),
                props: Base.seat,
                period: 1.4
            )

        // MARK: Ноги
        case .squat:
            PatternDefinition(
                start: Base.stand(.a(150, -30), torso: -88),
                end: Skeleton(hip: p(40.2, 73), torso: -55, arm: .a(170, 10), leg: Base.leg)
            )
        case .legPress:
            PatternDefinition(
                start: Skeleton(hip: p(35, 70), torso: -150, arm: .a(60, 0), leg: .a(-60, 10), foot: -60),
                end: Skeleton(hip: p(35, 70), torso: -150, arm: .a(60, 0), leg: .a(-25, -25), foot: -60),
                props: [
                    seg(33, 73.5, 7, 58.5, w: 5), seg(28, 75, 46, 75, w: 5), seg(30, 77, 30, 95),
                    seg(52, 72, 96, 52), plate(.ankle, 2.5, 1, angle: 65, length: 16),
                ]
            )
        case .legExtension:
            PatternDefinition(
                start: Base.sit(.a(100, 80), leg: .a(0, 95)),
                end: Base.sit(.a(100, 80), leg: .a(0, 5)),
                props: Base.seat + [Base.backrest(), Base.stack, pad(.ankle, 1, -3, 6, 6)]
            )
        case .lyingLegCurl:
            PatternDefinition(
                start: Skeleton(hip: p(45, 60), torso: 0, arm: .a(100, 10), leg: .a(180, 180), foot: 90),
                end: Skeleton(hip: p(45, 60), torso: 0, arm: .a(100, 10), leg: .a(180, 300), foot: 90),
                props: [block(20, 63.5, 68, 4.5), seg(26, 68, 26, 95), seg(82, 68, 82, 95), pad(.ankle, 0, -4, 6, 6)]
            )
        case .seatedLegCurl:
            PatternDefinition(
                start: Base.sit(.a(100, 80), leg: .a(0, 5)),
                end: Base.sit(.a(100, 80), leg: .a(0, 110)),
                props: Base.seat + [Base.backrest(), Base.stack, block(52, 63.5, 14, 3.5, front: true), pad(.ankle, 0, 3, 6, 6)]
            )
        case .splitSquat:
            PatternDefinition(
                start: Skeleton(hip: p(45, 58), torso: -90, arm: .a(90, 90), leg: .r(49.6, 92.8, .left), farLeg: .r(20.4, 82.6, .left), farFoot: 160),
                end: Skeleton(hip: p(45, 72), torso: -90, arm: .a(90, 90), leg: .r(49.6, 92.8, .left), farLeg: .r(20.4, 82.6, .left), farFoot: 160),
                props: [block(6, 84, 26, 4), seg(10, 88, 10, 95), seg(28, 88, 28, 95)]
            )
        case .hipThrust:
            PatternDefinition(
                start: Skeleton(hip: p(45, 82), torso: 228, arm: .r(45, 76, .left), leg: .r(66, 94, .left)),
                end: Skeleton(hip: p(55, 61.5), torso: 182.9, arm: .r(55, 55.5, .left), leg: .r(66, 94, .left)),
                props: [block(4, 63, 22, 32)],
                implementAnchor: .hip,
                implementOffset: p(0, -6)
            )
        case .calfRaise:
            PatternDefinition(
                start: Skeleton(hip: Base.standHip, torso: -90, arm: .a(60, -110), leg: .a(90, 90)),
                end: Skeleton(hip: p(50, 54), torso: -90, arm: .a(60, -110), leg: .a(90, 90), foot: 40),
                props: [pad(.shoulder, 0, -4.5, 16, 4), seg(34, 0, 34, 95)],
                period: 1.6
            )

        // MARK: Прес і кардіо
        case .plank:
            PatternDefinition(
                start: Skeleton(hip: p(45, 86), torso: -12, arm: .a(90, 0), leg: .r(10, 94, .right), foot: 100),
                end: Skeleton(hip: p(45, 84.3), torso: -10, arm: .a(90, 0), leg: .r(10, 94, .right), foot: 100),
                period: 3.2
            )
        case .hangingLegRaise:
            PatternDefinition(
                start: Skeleton(hip: p(55, 63), torso: -90, arm: .r(55, 4, .right), leg: .a(80, 100)),
                end: Skeleton(hip: p(55, 63), torso: -90, arm: .r(55, 4, .right), leg: .a(0, 0)),
                props: [seg(32, 4, 78, 4)],
                floorY: nil
            )
        case .cableCrunch:
            PatternDefinition(
                start: Skeleton(hip: p(50, 77), torso: -90, arm: .a(-60, 150), leg: .a(90, 180), foot: 120),
                end: Skeleton(hip: p(50, 77), torso: -20, arm: .a(10, 220), leg: .a(90, 180), foot: 120),
                props: [cable(to: 75, 1.5), disc(75, 1.5, 2.5), seg(60, 1.5, 100, 1.5)]
            )
        case .run:
            PatternDefinition(
                start: Skeleton(hip: p(50, 62), torso: -80, arm: .a(120, 60), leg: .a(45, 100), farArm: .a(60, -30), farLeg: .a(120, 160)),
                end: Skeleton(hip: p(50, 62), torso: -80, arm: .a(60, -30), leg: .a(120, 160), farArm: .a(120, 60), farLeg: .a(45, 100)),
                props: [seg(12, 97, 88, 97, w: 4), seg(86, 96, 92, 58), seg(92, 58, 80, 55)],
                floorY: nil,
                period: 0.9
            )
        case .rower:
            PatternDefinition(
                start: Skeleton(hip: p(40, 82), torso: -60, arm: .r(83, 62, .right), leg: .r(62.8, 86, .left)),
                end: Skeleton(hip: p(27, 82), torso: -110, arm: .r(23, 64, .right), leg: .r(62.8, 86, .left)),
                props: [
                    seg(5, 89, 90, 89), pad(.hip, 0, 4.5, 11, 3, front: false), seg(65, 78, 66, 92, w: 4),
                    disc(88, 74, 8), cable(to: 84, 72),
                ]
            )
        case .kettlebellSwing:
            PatternDefinition(start: Base.hinge(.a(110, 115), torso: -25), end: Base.stand(.a(-5, -5)), period: 1.6)
        }
    }

    // MARK: - Пози, що повторюються

    private func lying(arm: LimbPose) -> Skeleton {
        Skeleton(hip: p(62, 60), torso: 180, arm: arm, leg: .a(60, 95))
    }
}

// MARK: - Будівельні блоки

private func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }

private func seg(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, w: Double = 3) -> Prop {
    Prop(shape: .segment(p(x1, y1), p(x2, y2), width: w))
}

private func block(_ x: Double, _ y: Double, _ w: Double, _ h: Double, front: Bool = false) -> Prop {
    Prop(shape: .block(CGRect(x: x, y: y, width: w, height: h)), front: front)
}

private func disc(_ x: Double, _ y: Double, _ r: Double) -> Prop {
    Prop(shape: .disc(p(x, y), radius: r))
}

private func cable(_ from: JointRef = .hand, to x: Double, _ y: Double) -> Prop {
    Prop(shape: .cable(from: from, to: p(x, y)))
}

private func pad(_ at: JointRef, _ dx: Double, _ dy: Double, _ w: Double, _ h: Double, front: Bool = true) -> Prop {
    Prop(shape: .pad(at: at, offset: p(dx, dy), size: CGSize(width: w, height: h)), front: front)
}

private func plate(_ at: JointRef, _ dx: Double, _ dy: Double, angle: Double, length: Double) -> Prop {
    Prop(shape: .plate(at: at, offset: p(dx, dy), angle: angle, length: length), front: true)
}

private enum Base {
    static let standHip = p(50, 58)
    static let seatHip = p(45, 72)
    /// Стопа зафіксована в (50, 94) — коліно рахує IK, тож присід/тяга не «ковзають» по підлозі.
    static let leg = LimbPose.r(50, 94, .left)

    static func stand(_ arm: LimbPose, torso: Double = -90) -> Skeleton {
        Skeleton(hip: standHip, torso: torso, arm: arm, leg: leg)
    }

    static func hinge(_ arm: LimbPose, torso: Double = -20) -> Skeleton {
        Skeleton(hip: p(46.9, 58.7), torso: torso, arm: arm, leg: leg)
    }

    static func front(_ arm: LimbPose) -> Skeleton {
        Skeleton(hip: standHip, torso: -90, arm: arm, leg: .a(86, 90), foot: 30, frontal: true)
    }

    static func sit(_ arm: LimbPose, torso: Double = -95, leg: LimbPose = .a(10, 85)) -> Skeleton {
        Skeleton(hip: seatHip, torso: torso, arm: arm, leg: leg)
    }

    static let seat: [Prop] = [block(28, 74.5, 28, 4), seg(42, 78.5, 42, 95)]
    static let stack: Prop = block(84, 36, 9, 59)
    static let flatBench: [Prop] = [block(18, 63.5, 54, 4.5), seg(24, 68, 24, 95), seg(66, 68, 66, 95)]

    static func backrest(_ torso: Double = -95) -> Prop {
        let bottom = p(39.5, 74)
        return Prop(shape: .segment(bottom, bottom + .polar(31, torso), width: 5))
    }
}
