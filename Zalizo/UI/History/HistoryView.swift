import Charts
import SwiftUI

struct HistoryView: View {
    @Environment(TrainingHistory.self) private var history

    var body: some View {
        NavigationStack {
            List {
                if !history.items.isEmpty {
                    Section("Тренувань на тиждень") {
                        WeeklyChart(stats: ProgressAnalyzer(sessions: history.items).weeklyStats(weeks: 8, now: Date()))
                    }
                }
                Section {
                    ForEach(history.items) { session in
                        NavigationLink {
                            SessionDetailView(sessionID: session.id)
                        } label: {
                            SessionRow(session: session)
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { history.items[$0] }.forEach(history.delete)
                    }
                }
            }
            .overlay {
                if history.items.isEmpty {
                    ContentUnavailableView("Історія порожня", systemImage: "clock.arrow.circlepath", description: Text("Завершені тренування з'являться тут."))
                }
            }
            .navigationTitle("Історія")
        }
    }
}

private struct WeeklyChart: View {
    let stats: [WeekStat]

    var body: some View {
        Chart(stats) { week in
            BarMark(
                x: .value("Тиждень", week.weekStart, unit: .weekOfYear),
                y: .value("Тренування", week.sessionCount)
            )
            .foregroundStyle(.tint)
            .cornerRadius(4)
        }
        .chartYAxis {
            AxisMarks(values: .automatic(desiredCount: 3))
        }
        .frame(height: 140)
        .padding(.vertical, 8)
    }
}

private struct SessionRow: View {
    let session: TrainingSession

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(session.name).font(.headline)
                Spacer()
                Text(session.startedAt.formatted(date: .abbreviated, time: .omitted))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                Label(DurationFormatter.string(from: session.duration), systemImage: "clock")
                Label(WeightFormatter.volume(session.totalVolume), systemImage: "scalemass")
                Label("\(session.completedSetCount)", systemImage: "checkmark.circle")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            ForEach(session.exercises.prefix(3)) { exercise in
                Text("\(exercise.sets.count) × \(exercise.exerciseName)")
                    .font(.subheadline)
            }
            if session.exercises.count > 3 {
                Text("ще \(session.exercises.count - 3)…").font(.caption).foregroundStyle(.tertiary)
            }
            if !session.intervals.isEmpty {
                Label(session.intervals.map(\.workoutName).joined(separator: ", "), systemImage: "timer")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
    }
}

struct SessionDetailView: View {
    @Environment(TrainingHistory.self) private var history
    let sessionID: UUID

    var body: some View {
        if let session = history.item(id: sessionID) {
            let records = ProgressAnalyzer(sessions: history.items).personalRecords(in: session)
            List {
                Section {
                    LabeledContent("Дата", value: session.startedAt.formatted(date: .long, time: .shortened))
                    LabeledContent("Тривалість", value: DurationFormatter.string(from: session.duration))
                    LabeledContent("Об'єм", value: WeightFormatter.volume(session.totalVolume))
                    LabeledContent("Підходи", value: "\(session.completedSetCount)")
                }
                if !records.isEmpty {
                    Section("Рекорди") {
                        ForEach(records) { PersonalRecordRow(record: $0) }
                    }
                }
                SessionItemsList(session: session)
            }
            .navigationTitle(session.name)
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ContentUnavailableView("Тренування не знайдено", systemImage: "questionmark")
        }
    }
}
