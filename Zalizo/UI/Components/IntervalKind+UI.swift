import SwiftUI

/// Візуальне представлення типу інтервалу винесене в розширення UI-шару,
/// щоб доменна модель не імпортувала SwiftUI (Single Responsibility).
extension IntervalKind {
    var color: Color {
        switch self {
        case .warmup: .orange
        case .work: .red
        case .rest: .teal
        case .cooldown: .indigo
        }
    }

    var symbol: String {
        switch self {
        case .warmup: "flame"
        case .work: "bolt.fill"
        case .rest: "pause.circle"
        case .cooldown: "wind"
        }
    }
}

/// Кольорова смужка-таймлайн тренування: ширина відрізка пропорційна тривалості.
struct ScheduleStrip: View {
    let schedule: [ScheduledInterval]
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            let total = max(schedule.last?.endOffset ?? 1, 1)
            HStack(spacing: 1) {
                ForEach(schedule, id: \.index) { item in
                    Rectangle()
                        .fill(item.interval.kind.color.gradient)
                        .frame(width: max(1, proxy.size.width * item.interval.duration / total - 1))
                }
            }
        }
        .frame(height: height)
        .clipShape(Capsule())
        .background(Capsule().fill(.quaternary))
    }
}
