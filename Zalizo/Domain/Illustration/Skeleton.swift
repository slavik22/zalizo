import CoreGraphics
import Foundation

// MARK: - Геометрія

extension CGPoint {
    static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y) }
    static func - (lhs: CGPoint, rhs: CGPoint) -> CGPoint { CGPoint(x: lhs.x - rhs.x, y: lhs.y - rhs.y) }
    static func * (lhs: CGPoint, rhs: Double) -> CGPoint { CGPoint(x: lhs.x * rhs, y: lhs.y * rhs) }

    var length: Double { (x * x + y * y).squareRoot() }

    /// Вектор заданої довжини під кутом у градусах (0° — праворуч, 90° — вниз, екранні координати).
    static func polar(_ length: Double, _ degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: length * cos(radians), y: length * sin(radians))
    }

    func lerp(to other: CGPoint, _ t: Double) -> CGPoint { self + (other - self) * t }
    func distance(to other: CGPoint) -> Double { (other - self).length }
}

/// Пропорції фігури (в умовних одиницях, поле ~100×100). Однакові для всіх вправ — звідси єдиний стиль.
enum Proportions {
    static let torso = 30.0
    static let neck = 9.0
    static let upperArm = 15.0
    static let forearm = 14.0
    static let thigh = 18.0
    static let shin = 18.0
    static let foot = 6.0
    static let headRadius = 6.0
    static let shoulderHalfWidth = 7.0
    static let hipHalfWidth = 4.0
}

enum BodySegment: Hashable, CaseIterable {
    case torso, upperArm, forearm, thigh, shin
}

// MARK: - Кінцівка

/// Куди згинається суглоб: праворуч чи ліворуч від напрямку «корінь → ціль».
enum Bend: Equatable {
    case left, right
    var flipped: Bend { self == .left ? .right : .left }
}

/// Поза кінцівки задається одним із двох способів:
/// - `angles` — пряма кінематика: абсолютні кути двох сегментів;
/// - `reach` — обернена кінематика (IK): точка, куди має дістати кисть/стопа.
///   Так зручно фіксувати стопи на підлозі чи руки на перекладині — довжини кісток зберігаються автоматично.
enum LimbPose: Equatable {
    case angles(Double, Double)
    case reach(CGPoint, Bend)

    static func a(_ first: Double, _ second: Double) -> LimbPose { .angles(first, second) }
    static func r(_ x: Double, _ y: Double, _ bend: Bend) -> LimbPose { .reach(CGPoint(x: x, y: y), bend) }

    /// Дзеркальне відображення для виду спереду (дальня рука/нога).
    func mirrored(aroundX centerX: Double) -> LimbPose {
        switch self {
        case .angles(let first, let second):
            .angles(180 - first, 180 - second)
        case .reach(let target, let bend):
            .reach(CGPoint(x: 2 * centerX - target.x, y: target.y), bend.flipped)
        }
    }

    static func lerp(_ a: LimbPose, _ b: LimbPose, _ t: Double) -> LimbPose {
        switch (a, b) {
        case let (.angles(a1, a2), .angles(b1, b2)):
            .angles(a1 + (b1 - a1) * t, a2 + (b2 - a2) * t)
        case let (.reach(p, bend), .reach(q, _)):
            .reach(p.lerp(to: q, t), bend)
        default:
            t < 0.5 ? a : b
        }
    }

    /// Повертає (середній суглоб, кінцеву точку): лікоть і кисть або коліно і щиколотку.
    func solve(from root: CGPoint, lengths: (Double, Double)) -> (CGPoint, CGPoint) {
        let (l1, l2) = lengths
        switch self {
        case .angles(let first, let second):
            let middle = root + .polar(l1, first)
            return (middle, middle + .polar(l2, second))

        case .reach(let target, let bend):
            let vector = target - root
            let rawDistance = vector.length
            let distance = min(max(rawDistance, abs(l1 - l2) + 0.001), l1 + l2 - 0.001)
            let direction = rawDistance > 0.0001 ? vector * (1 / rawDistance) : CGPoint(x: 0, y: 1)
            // Закон косинусів: відстань від кореня до проєкції ліктя на лінію «корінь → ціль».
            let along = (l1 * l1 - l2 * l2 + distance * distance) / (2 * distance)
            let height = max(0, l1 * l1 - along * along).squareRoot()
            // Праворуч від напрямку руху в екранних координатах (y вниз).
            let perpendicular = CGPoint(x: -direction.y, y: direction.x)
            let sign: Double = bend == .right ? 1 : -1
            let middle = root + direction * along + perpendicular * (height * sign)
            return (middle, root + direction * distance)
        }
    }
}

// MARK: - Скелет

/// Поза всієї фігури. Знає лише кути та цілі — координати суглобів обчислюються в `joints()`.
struct Skeleton: Equatable {
    var hip: CGPoint
    var torso: Double
    var arm: LimbPose
    var leg: LimbPose
    var foot: Double = 0
    var farArm: LimbPose?
    var farLeg: LimbPose?
    var farFoot: Double?
    /// Вид спереду: плечі й таз мають ширину, дальні кінцівки дзеркалюються.
    var frontal = false

    /// Заповнює дальні кінцівки: збоку вони збігаються з ближніми, спереду — дзеркальні.
    func resolved() -> Skeleton {
        var copy = self
        copy.farArm = farArm ?? (frontal ? arm.mirrored(aroundX: hip.x) : arm)
        copy.farLeg = farLeg ?? (frontal ? leg.mirrored(aroundX: hip.x) : leg)
        copy.farFoot = farFoot ?? (frontal ? 180 - foot : foot)
        return copy
    }

    static func lerp(_ start: Skeleton, _ end: Skeleton, _ t: Double) -> Skeleton {
        let a = start.resolved()
        let b = end.resolved()
        return Skeleton(
            hip: a.hip.lerp(to: b.hip, t),
            torso: a.torso + (b.torso - a.torso) * t,
            arm: .lerp(a.arm, b.arm, t),
            leg: .lerp(a.leg, b.leg, t),
            foot: a.foot + (b.foot - a.foot) * t,
            farArm: .lerp(a.farArm!, b.farArm!, t),
            farLeg: .lerp(a.farLeg!, b.farLeg!, t),
            farFoot: a.farFoot! + (b.farFoot! - a.farFoot!) * t,
            frontal: a.frontal
        )
    }

    func joints() -> Joints {
        let pose = resolved()
        let shoulder = hip + .polar(Proportions.torso, torso)
        let head = shoulder + .polar(Proportions.neck, torso)
        let shoulderOffset = CGPoint(x: frontal ? Proportions.shoulderHalfWidth : 0, y: 0)
        let hipOffset = CGPoint(x: frontal ? Proportions.hipHalfWidth : 0, y: 0)

        func side(shoulder: CGPoint, hip: CGPoint, arm: LimbPose, leg: LimbPose, foot: Double) -> Joints.Side {
            let (elbow, hand) = arm.solve(from: shoulder, lengths: (Proportions.upperArm, Proportions.forearm))
            let (knee, ankle) = leg.solve(from: hip, lengths: (Proportions.thigh, Proportions.shin))
            return Joints.Side(
                shoulder: shoulder, elbow: elbow, hand: hand,
                hip: hip, knee: knee, ankle: ankle, toe: ankle + .polar(Proportions.foot, foot)
            )
        }

        return Joints(
            head: head,
            neck: shoulder,
            pelvis: hip,
            near: side(shoulder: shoulder + shoulderOffset, hip: hip + hipOffset, arm: pose.arm, leg: pose.leg, foot: pose.foot),
            far: side(shoulder: shoulder - shoulderOffset, hip: hip - hipOffset, arm: pose.farArm!, leg: pose.farLeg!, foot: pose.farFoot!)
        )
    }
}

enum JointRef: Equatable {
    case hand, farHand, hip, shoulder, ankle, knee
}

struct Joints {
    struct Side {
        var shoulder, elbow, hand, hip, knee, ankle, toe: CGPoint
        var points: [CGPoint] { [shoulder, elbow, hand, hip, knee, ankle, toe] }
    }

    var head: CGPoint
    var neck: CGPoint
    var pelvis: CGPoint
    var near: Side
    var far: Side

    func point(_ ref: JointRef) -> CGPoint {
        switch ref {
        case .hand: near.hand
        case .farHand: far.hand
        case .hip: pelvis
        case .shoulder: neck
        case .ankle: near.ankle
        case .knee: near.knee
        }
    }

    var allPoints: [CGPoint] {
        let r = Proportions.headRadius
        return [head + CGPoint(x: -r, y: -r), head + CGPoint(x: r, y: r), neck, pelvis] + near.points + far.points
    }
}
