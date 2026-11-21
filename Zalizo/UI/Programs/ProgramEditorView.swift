import SwiftUI

struct ProgramEditorView: View {
    @Environment(ProgramLibrary.self) private var programs
    @Environment(ExerciseLibrary.self) private var exercises
    @Environment(WorkoutLibrary.self) private var workouts
    @Environment(TrainingRecorder.self) private var recorder
    @Environment(TrainingHistory.self) private var history
    let programID: UUID

    @State private var metric: SessionMetric = .volume
    @State private var showExercisePicker = false
    @State private var showIntervalPicker = false
    @State private var editing: PlannedExercise?

    var body: some View {
        if let program = programs.item(id: programID) {
            content(program)
        } else {
            ContentUnavailableView("Програму не знайдено", systemImage: "questionmark")
        }
    }

    private func content(_ program: Program) -> some View {
        List {
            Section {
                TextField("Назва програми", text: Binding(
                    get: { program.name },
                    set: { name in programs.mutate(programID) { $0.name = name } }
                ))
                .font(.title3.weight(.semibold))
            }

            let points = StatisticsCalculator(sessions: history.items).programSeries(programID, metric: metric)
            if !points.isEmpty {
                Section {
                    ProgramProgressCard(points: points, metric: $metric)
                } header: {
                    Text("Прогрес · \(Plural.uk(points.count, "тренування", "тренування", "тренувань"))")
                }
            }

            Section {
                ForEach(program.items) { item in
                    row(item)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            if case .exercise(let plan) = item { editing = plan }
                        }
                }
                .onMove { from, to in
                    programs.mutate(programID) { $0.items.move(fromOffsets: from, toOffset: to) }
                }
                .onDelete { offsets in
                    programs.mutate(programID) { $0.items.remove(atOffsets: offsets) }
                }

                Button("Додати вправи", systemImage: "plus.circle.fill") { showExercisePicker = true }
                Button("Додати інтервальне тренування", systemImage: "timer") { showIntervalPicker = true }
            } header: {
                Text("Вправи")
            } footer: {
                Text("Натисніть на вправу, щоб налаштувати підходи. «Змінити» дозволяє перевпорядкувати.")
            }
        }
        .navigationTitle(program.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .safeAreaInset(edge: .bottom) {
            Button {
                recorder.start(program)
            } label: {
                Label(recorder.session == nil ? "Почати тренування" : "Повернутися до тренування", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
            .disabled(program.items.isEmpty)
            .padding()
            .background(.bar)
        }
        .sheet(isPresented: $showExercisePicker) {
            ExercisePickerView { selected in
                programs.mutate(programID) { program in
                    program.items += selected.map {
                        .exercise(PlannedExercise(exerciseID: $0.id, sets: PlannedExercise.defaultSets(for: $0.tracking)))
                    }
                }
            }
        }
        .sheet(isPresented: $showIntervalPicker) {
            IntervalWorkoutPicker { workout in
                programs.mutate(programID) { $0.items.append(.intervals(IntervalReference(workoutID: workout.id))) }
            }
        }
        .sheet(item: $editing) { plan in
            PlannedExerciseEditor(plan: plan, exercise: exercises.exercise(id: plan.exerciseID)) { updated in
                programs.mutate(programID) { program in
                    if let index = program.items.firstIndex(where: { $0.id == updated.id }) {
                        program.items[index] = .exercise(updated)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ item: ProgramItem) -> some View {
        switch item {
        case .exercise(let plan):
            let exercise = exercises.exercise(id: plan.exerciseID)
            HStack(spacing: 12) {
                ExerciseBadge(exercise: exercise)
                VStack(alignment: .leading, spacing: 2) {
                    Text(exercise?.name ?? "Невідома вправа").font(.headline)
                    Text(plan.setsSummary(exercise?.tracking ?? .weightReps))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    if !plan.note.isEmpty {
                        Text(plan.note).font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Spacer()
                Label(RestOptions.title(plan.restSeconds), systemImage: "timer")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 2)

        case .intervals(let reference):
            let workout = workouts.workout(id: reference.workoutID)
            HStack(spacing: 12) {
                Image(systemName: "timer")
                    .font(.title3)
                    .foregroundStyle(.orange)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.orange.opacity(0.15)))
                VStack(alignment: .leading, spacing: 4) {
                    Text(workout?.name ?? "Видалений таймер").font(.headline)
                    if let workout {
                        Text("Інтервали · \(DurationFormatter.string(from: workout.totalDuration))")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        ScheduleStrip(schedule: workout.schedule(), height: 5)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct PlannedExerciseEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: PlannedExercise
    let exercise: Exercise?
    let onSave: (PlannedExercise) -> Void

    init(plan: PlannedExercise, exercise: Exercise?, onSave: @escaping (PlannedExercise) -> Void) {
        _draft = State(initialValue: plan)
        self.exercise = exercise
        self.onSave = onSave
    }

    private var fields: [SetField] { (exercise?.tracking ?? .weightReps).strategy.fields }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("Підхід").frame(width: 60, alignment: .leading)
                        Spacer()
                        ForEach(fields) { field in
                            Text(field.title).frame(width: 76)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                    ForEach(draft.sets.indices, id: \.self) { index in
                        HStack {
                            Text("\(index + 1)")
                                .font(.headline)
                                .frame(width: 60, alignment: .leading)
                            Spacer()
                            ForEach(fields) { field in
                                NumberField(placeholder: "—", value: $draft.sets[index][field], allowsDecimal: field.allowsDecimal)
                                    .setFieldStyle()
                                    .padding(.horizontal, 6)
                            }
                        }
                    }
                    .onDelete { draft.sets.remove(atOffsets: $0) }

                    Button("Додати підхід", systemImage: "plus") {
                        draft.sets.append(draft.sets.last ?? SetValues())
                    }
                } header: {
                    Text("Підходи")
                }

                Section("Відпочинок між підходами") {
                    Picker("Відпочинок", selection: $draft.restSeconds) {
                        ForEach(RestOptions.all, id: \.self) { Text(RestOptions.title($0)).tag($0) }
                    }
                }

                Section("Нотатка") {
                    TextField("Наприклад: хват ширше плечей", text: $draft.note, axis: .vertical)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(exercise?.name ?? "Вправа")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        onSave(draft)
                        dismiss()
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") { hideKeyboard() }
                }
            }
        }
    }
}
