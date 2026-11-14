import Charts
import SwiftUI

struct ExerciseListView: View {
    @Environment(ExerciseLibrary.self) private var library
    @Environment(TrainingHistory.self) private var history
    @State private var query = ""
    @State private var showCustomForm = false

    var body: some View {
        NavigationStack {
            let found = library.search(query)
            let analyzer = ProgressAnalyzer(sessions: history.items)
            List {
                ForEach(MuscleGroup.allCases) { group in
                    let items = found.filter { $0.muscle == group }
                    if !items.isEmpty {
                        Section(group.title) {
                            ForEach(items) { exercise in
                                NavigationLink {
                                    ExerciseDetailView(exercise: exercise)
                                } label: {
                                    row(exercise, sessions: analyzer.records(for: exercise.id).sessionCount)
                                }
                                .swipeActions {
                                    if exercise.isCustom {
                                        Button("Видалити", systemImage: "trash", role: .destructive) {
                                            library.delete(exercise)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $query, prompt: "Пошук вправи")
            .navigationTitle("Вправи")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Нова вправа", systemImage: "plus") { showCustomForm = true }
                }
            }
            .sheet(isPresented: $showCustomForm) {
                CustomExerciseForm()
            }
        }
    }

    private func row(_ exercise: Exercise, sessions: Int) -> some View {
        HStack(spacing: 12) {
            ExerciseBadge(exercise: exercise, size: 48)
            VStack(alignment: .leading) {
                Text(exercise.name)
                Text(exercise.equipment.title + (exercise.isCustom ? " · своя" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if sessions > 0 {
                Text(Plural.uk(sessions, "раз", "рази", "разів"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

struct ExerciseDetailView: View {
    @Environment(TrainingHistory.self) private var history
    let exercise: Exercise

    var body: some View {
        let analyzer = ProgressAnalyzer(sessions: history.items)
        let strategy = exercise.tracking.strategy
        let records = analyzer.records(for: exercise.id)
        let points = analyzer.progress(for: exercise.id)
        let entries = analyzer.entries(for: exercise.id).reversed()

        List {
            Section {
                VStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(exercise.muscle.color.opacity(0.12))
                        ExerciseFigure(illustration: .make(for: exercise), animated: true)
                            .padding(16)
                    }
                    .frame(height: 240)
                    HStack {
                        Label(exercise.muscle.title, systemImage: "figure.strengthtraining.traditional")
                            .foregroundStyle(exercise.muscle.color)
                        Spacer()
                        Text("\(exercise.equipment.title) · \(exercise.tracking.title)")
                            .foregroundStyle(.secondary)
                    }
                    .font(.subheadline.weight(.medium))
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12))
            }

            if records.sessionCount > 0 {
                Section("Рекорди") {
                    if let best = records.bestScore {
                        LabeledContent(strategy.scoreTitle, value: strategy.formatScore(best))
                    }
                    if let heaviest = records.heaviestWeight {
                        LabeledContent("Найбільша вага", value: "\(WeightFormatter.string(heaviest)) кг")
                    }
                    if let volume = records.bestSetVolume {
                        LabeledContent("Найбільший об'єм підходу", value: WeightFormatter.volume(volume))
                    }
                    LabeledContent("Тренувань", value: "\(records.sessionCount)")
                }
            }

            if points.count > 1 {
                Section("Прогрес · \(strategy.scoreTitle)") {
                    Chart(points) { point in
                        LineMark(x: .value("Дата", point.date), y: .value(strategy.scoreTitle, point.value))
                            .interpolationMethod(.catmullRom)
                        PointMark(x: .value("Дата", point.date), y: .value(strategy.scoreTitle, point.value))
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .foregroundStyle(exercise.muscle.color)
                    .frame(height: 200)
                    .padding(.vertical, 8)
                }
            }

            Section("Історія") {
                if entries.isEmpty {
                    Text("Ще не виконувалась").foregroundStyle(.secondary)
                }
                ForEach(Array(entries)) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.sessionName).font(.headline)
                            Spacer()
                            Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        ForEach(Array(entry.exercise.completedSets.enumerated()), id: \.element.id) { index, set in
                            Text("\(index + 1).  \(strategy.format(set.values))")
                                .font(.subheadline)
                                .monospacedDigit()
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
