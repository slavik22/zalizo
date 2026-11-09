import SwiftUI

struct ProgramListView: View {
    @Environment(ProgramLibrary.self) private var programs
    @Environment(ExerciseLibrary.self) private var exercises
    @Environment(TrainingHistory.self) private var history
    @Environment(TrainingRecorder.self) private var recorder
    @Environment(WorkoutLibrary.self) private var workouts
    @State private var path: [UUID] = []

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    if let session = recorder.session {
                        Button {
                            recorder.isPresented = true
                        } label: {
                            HStack {
                                Image(systemName: "figure.strengthtraining.traditional")
                                    .font(.title2)
                                VStack(alignment: .leading) {
                                    Text("Тренування триває").font(.headline)
                                    TimelineView(.periodic(from: .now, by: 1)) { context in
                                        Text("\(session.name) · \(DurationFormatter.string(from: context.date.timeIntervalSince(session.startedAt)))")
                                            .font(.subheadline)
                                            .monospacedDigit()
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.up")
                            }
                            .foregroundStyle(.white)
                        }
                        .listRowBackground(Color.green)
                    } else {
                        Button {
                            recorder.startEmpty()
                        } label: {
                            Label("Почати порожнє тренування", systemImage: "plus")
                                .font(.headline)
                        }
                    }
                }

                Section("Мої програми") {
                    ForEach(programs.items) { program in
                        NavigationLink(value: program.id) {
                            ProgramRow(program: program, lastPerformed: lastPerformed(program))
                        }
                        .swipeActions {
                            Button("Видалити", systemImage: "trash", role: .destructive) {
                                programs.delete(program)
                            }
                        }
                        .contextMenu {
                            Button("Почати", systemImage: "play.fill") { recorder.start(program) }
                            Button("Видалити", systemImage: "trash", role: .destructive) { programs.delete(program) }
                        }
                    }
                }
            }
            .overlay {
                if programs.items.isEmpty {
                    ContentUnavailableView("Немає програм", systemImage: "dumbbell", description: Text("Створіть програму або візьміть шаблон через «+»."))
                }
            }
            .navigationTitle("Тренування")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("Нова програма", systemImage: "square.and.pencil") {
                            path.append(programs.create().id)
                        }
                        Section("Шаблони") {
                            ForEach(ProgramTemplate.allCases) { template in
                                Button {
                                    let finisher = template == .fullBody ? workouts.workouts.first?.id : nil
                                    path.append(programs.create(from: template, finisher: finisher).id)
                                } label: {
                                    Text(template.title)
                                    Text(template.subtitle)
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ProgramEditorView(programID: id)
            }
        }
    }

    private func lastPerformed(_ program: Program) -> Date? {
        history.items.first { $0.programID == program.id }?.startedAt
    }
}

private struct ProgramRow: View {
    @Environment(ExerciseLibrary.self) private var exercises
    @Environment(TrainingRecorder.self) private var recorder
    let program: Program
    let lastPerformed: Date?

    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(program.name).font(.headline)
                Text(exerciseNames)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                HStack(spacing: 10) {
                    Label(Plural.uk(program.plannedExercises.count, "вправа", "вправи", "вправ"), systemImage: "dumbbell")
                    if program.items.contains(where: { if case .intervals = $0 { true } else { false } }) {
                        Label("інтервали", systemImage: "timer")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if let lastPerformed {
                    Text("Востаннє \(lastPerformed.formatted(.relative(presentation: .named)))")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            Spacer()
            Button {
                recorder.start(program)
            } label: {
                Image(systemName: "play.fill")
                    .padding(6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.circle)
            .tint(.green)
            .disabled(program.items.isEmpty)
        }
        .padding(.vertical, 4)
    }

    private var exerciseNames: String {
        let names = program.plannedExercises.compactMap { exercises.exercise(id: $0.exerciseID)?.name }
        return names.isEmpty ? "Порожня програма" : names.joined(separator: ", ")
    }
}
