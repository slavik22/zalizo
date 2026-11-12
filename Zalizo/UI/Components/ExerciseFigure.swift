import SwiftUI

/// Ілюстрація вправи: статична (мініатюри) або анімована (екран вправи).
struct ExerciseFigure: View {
    let illustration: ExerciseIllustration
    var animated = false
    /// Яку фазу руху показувати в статиці (0 — початок, 1 — кінець).
    var staticProgress = 0.8

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if animated {
            TimelineView(.animation) { context in
                canvas(progress: Self.progress(at: context.date, period: illustration.pattern.definition.period))
            }
        } else {
            canvas(progress: staticProgress)
        }
    }

    private func canvas(progress: Double) -> some View {
        Canvas { context, size in
            FigureRenderer(illustration: illustration, palette: FigurePalette(colorScheme))
                .draw(in: &context, size: size, progress: progress)
        }
    }

    /// Плавне «туди-назад»: 0 → 1 → 0 за один період.
    static func progress(at date: Date, period: Double) -> Double {
        let phase = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: period) / period
        return (1 - cos(phase * 2 * .pi)) / 2
    }
}

struct FigurePalette {
    let ink: Color
    let prop: Color
    let floor: Color
    let plateCore: Color

    init(_ scheme: ColorScheme) {
        if scheme == .dark {
            ink = Color(white: 0.92)
            prop = Color(white: 0.42)
            floor = Color(white: 0.3)
            plateCore = Color(white: 0.25)
        } else {
            ink = Color(red: 0.16, green: 0.18, blue: 0.24)
            prop = Color(white: 0.74)
            floor = Color(white: 0.84)
            plateCore = Color(white: 0.92)
        }
    }
}

/// Малює фігуру за суглобами. Не знає про конкретні вправи — лише про скелет, реквізит і снаряд.
struct FigureRenderer {
    let illustration: ExerciseIllustration
    let palette: FigurePalette

    private let limbWidth = 5.2
    private let torsoWidth = 7.0

    func draw(in context: inout GraphicsContext, size: CGSize, progress: Double) {
        let definition = illustration.pattern.definition
        let joints = definition.pose(at: progress).joints()
        let frame = Self.contentBounds(definition)
        let scale = min(size.width / frame.width, size.height / frame.height)
        context.translateBy(
            x: (size.width - frame.width * scale) / 2 - frame.minX * scale,
            y: (size.height - frame.height * scale) / 2 - frame.minY * scale
        )
        context.scaleBy(x: scale, y: scale)
        let g = context

        let accent = illustration.muscle.color
        let frontal = definition.start.frontal
        let farOpacity = frontal ? 1.0 : 0.35

        func color(_ segment: BodySegment) -> Color {
            illustration.highlight.contains(segment) ? accent : palette.ink
        }

        func line(_ a: CGPoint, _ b: CGPoint, _ color: Color, _ width: Double) {
            var path = Path()
            path.move(to: a)
            path.addLine(to: b)
            g.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }

        func disc(_ center: CGPoint, _ radius: Double, _ color: Color) {
            g.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
        }

        func drawProp(_ prop: Prop) {
            switch prop.shape {
            case let .segment(a, b, width):
                line(a, b, palette.prop, width)
            case .block(let rect):
                g.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(palette.prop))
            case let .disc(center, radius):
                disc(center, radius, palette.prop)
            case let .cable(from, to):
                line(joints.point(from), to, palette.prop, 1.2)
            case let .pad(at, offset, size):
                let center = joints.point(at) + offset
                let rect = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
                g.fill(Path(roundedRect: rect, cornerRadius: min(size.width, size.height) / 2), with: .color(palette.prop))
            case let .plate(at, offset, angle, length):
                let center = joints.point(at) + offset
                let half = CGPoint.polar(length / 2, angle)
                line(center - half, center + half, palette.prop, 3.5)
            }
        }

        func drawLeg(_ side: Joints.Side, opacity: Double) {
            line(side.hip, side.knee, color(.thigh).opacity(opacity), limbWidth)
            line(side.knee, side.ankle, color(.shin).opacity(opacity), limbWidth)
            line(side.ankle, side.toe, palette.ink.opacity(opacity), limbWidth * 0.8)
        }

        func drawArm(_ side: Joints.Side, opacity: Double) {
            line(side.shoulder, side.elbow, color(.upperArm).opacity(opacity), limbWidth)
            line(side.elbow, side.hand, color(.forearm).opacity(opacity), limbWidth * 0.92)
        }

        func drawImplement(at anchor: CGPoint, opacity: Double) {
            switch illustration.implement {
            case .none:
                break
            case .barbell:
                disc(anchor, 8, palette.ink.opacity(opacity))
                disc(anchor, 2.4, palette.plateCore.opacity(opacity))
            case .dumbbell:
                disc(anchor, 4.3, palette.ink.opacity(opacity))
                disc(anchor, 1.3, palette.plateCore.opacity(opacity))
            case .kettlebell:
                disc(anchor + CGPoint(x: 0, y: 6), 5, palette.ink.opacity(opacity))
                var handle = Path()
                handle.addArc(center: anchor + CGPoint(x: 0, y: 2), radius: 3, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                g.stroke(handle, with: .color(palette.ink.opacity(opacity)), lineWidth: 1.8)
            }
        }

        // 1. Підлога й реквізит позаду фігури.
        if let floorY = definition.floorY {
            line(CGPoint(x: frame.minX + 3, y: floorY + 1.5), CGPoint(x: frame.maxX - 3, y: floorY + 1.5), palette.floor, 1.6)
        }
        definition.props.filter { !$0.front }.forEach(drawProp)

        // 2. Дальні кінцівки (збоку — напівпрозорі).
        drawLeg(joints.far, opacity: farOpacity)
        let implementAnchor = joints.point(definition.implementAnchor) + definition.implementOffset
        if illustration.implement == .dumbbell || illustration.implement == .kettlebell, definition.implementAnchor == .hand {
            drawImplement(at: joints.far.hand, opacity: farOpacity)
        }
        drawArm(joints.far, opacity: farOpacity)

        // 3. Тулуб і голова.
        if frontal {
            line(joints.far.shoulder, joints.near.shoulder, color(.torso), limbWidth)
            line(joints.far.hip, joints.near.hip, color(.torso), limbWidth)
        }
        line(joints.pelvis, joints.neck, color(.torso), torsoWidth)
        disc(joints.head, Proportions.headRadius, palette.ink)

        // 4. Ближні кінцівки і снаряд.
        drawLeg(joints.near, opacity: 1)
        drawArm(joints.near, opacity: 1)
        if illustration.implement == .barbell || definition.implementAnchor == .hand {
            drawImplement(at: implementAnchor, opacity: 1)
        }

        // 5. Реквізит поверх фігури (валики, подушки).
        definition.props.filter(\.front).forEach(drawProp)
    }

    /// Рамка, що вміщує фігуру в обох позах і весь реквізит.
    /// Мінімальний розмір фіксований — тому масштаб фігур однаковий у всіх вправах.
    static func contentBounds(_ definition: PatternDefinition) -> CGRect {
        var points: [CGPoint] = []
        for t in [0.0, 0.5, 1.0] {
            points += definition.pose(at: t).joints().allPoints
        }
        for prop in definition.props {
            switch prop.shape {
            case let .segment(a, b, _): points += [a, b]
            case .block(let rect): points += [rect.origin, CGPoint(x: rect.maxX, y: rect.maxY)]
            case let .disc(center, radius): points += [center - CGPoint(x: radius, y: radius), center + CGPoint(x: radius, y: radius)]
            case let .cable(_, to): points.append(to)
            case .pad, .plate: break
            }
        }
        if let floorY = definition.floorY {
            points.append(CGPoint(x: 50, y: floorY + 3))
        }
        let minX = points.map(\.x).min() ?? 0
        let maxX = points.map(\.x).max() ?? 100
        let minY = points.map(\.y).min() ?? 0
        let maxY = points.map(\.y).max() ?? 100
        var rect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY).insetBy(dx: -7, dy: -7)
        let side = 96.0
        if rect.width < side { rect = rect.insetBy(dx: -(side - rect.width) / 2, dy: 0) }
        if rect.height < side { rect = rect.insetBy(dx: 0, dy: -(side - rect.height) / 2) }
        return rect
    }
}
