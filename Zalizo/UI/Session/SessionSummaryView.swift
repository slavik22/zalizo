import SwiftUI

struct SessionSummaryView: View {
    @Environment(\.dismiss) private var dismiss
    let summary: SessionSummary

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: summary.records.isEmpty ? "checkmark.seal.fill" : "trophy.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(summary.records.isEmpty ? .green : .yellow)
                        Text("Чудова робота!").font(.title.bold())
                        Text(summary.session.name).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical)
                }

                Section {
                    LabeledContent("Тривалість", value: DurationFormatter.string(from: summary.session.duration))
                    LabeledContent("Об'єм", value: WeightFormatter.volume(summary.session.totalVolume))
                    LabeledContent("Підходи", value: "\(summary.session.completedSetCount)")
                    LabeledContent("Вправи", value: "\(summary.session.exercises.count)")
                }

                if !summary.records.isEmpty {
                    Section("Нові рекорди") {
                        ForEach(summary.records) { record in
                            PersonalRecordRow(record: record)
                        }
                    }
                }

                SessionItemsList(session: summary.session)
            }
            .navigationTitle("Підсумок")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}

struct PersonalRecordRow: View {
    let record: PersonalRecord

    var body: some View {
        HStack {
            Image(systemName: "trophy.fill").foregroundStyle(.yellow)
            VStack(alignment: .leading) {
                Text(record.exerciseName).font(.headline)
                Text(record.title).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(record.value).font(.headline).monospacedDigit()
        }
    }
}

/// Вправи й підходи тренування (спільне для підсумку та деталей історії).
struct SessionItemsList: View {
    let session: TrainingSession

    var body: some View {
        ForEach(session.items) { item in
            switch item {
            case .exercise(let exercise):
                Section(exercise.exerciseName) {
                    let strategy = exercise.tracking.strategy
                    ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                        HStack {
                            Text("\(index + 1)")
                                .font(.headline)
                                .frame(width: 28, alignment: .leading)
                            Text(strategy.format(set.values)).monospacedDigit()
                            Spacer()
                            if exercise.tracking == .weightReps {
                                Text("1ПМ ≈ \(strategy.formatScore(strategy.score(of: set.values)))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            case .intervals(let intervals):
                Section("Інтервали") {
                    Label("\(intervals.workoutName) · \(DurationFormatter.string(from: intervals.duration))", systemImage: "timer")
                }
            }
        }
    }
}
