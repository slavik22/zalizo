import SwiftUI

/// Редагує копію інтервалу; зміни повертаються лише після «Зберегти».
struct IntervalEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: Interval
    @State private var minutes: Int
    @State private var seconds: Int
    let onSave: (Interval) -> Void

    init(interval: Interval, onSave: @escaping (Interval) -> Void) {
        _draft = State(initialValue: interval)
        _minutes = State(initialValue: Int(interval.duration) / 60)
        _seconds = State(initialValue: Int(interval.duration) % 60)
        self.onSave = onSave
    }

    private var duration: TimeInterval { TimeInterval(minutes * 60 + seconds) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Тип") {
                    Picker("Тип", selection: $draft.kind) {
                        ForEach(IntervalKind.allCases, id: \.self) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)
                }
                Section("Назва") {
                    TextField(draft.kind.title, text: $draft.name)
                }
                Section("Тривалість") {
                    HStack(spacing: 0) {
                        Picker("Хвилини", selection: $minutes) {
                            ForEach(0..<60, id: \.self) { Text("\($0) хв").tag($0) }
                        }
                        Picker("Секунди", selection: $seconds) {
                            ForEach(0..<60, id: \.self) { Text("\($0) с").tag($0) }
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 150)
                }
            }
            .navigationTitle("Інтервал")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Скасувати") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Зберегти") {
                        draft.duration = duration
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(duration == 0)
                }
            }
        }
        .presentationDetents([.large])
    }
}

struct BlockEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: RepeatBlock
    let onSave: (RepeatBlock) -> Void

    init(block: RepeatBlock, onSave: @escaping (RepeatBlock) -> Void) {
        _draft = State(initialValue: block)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Назва") {
                    TextField("Блок", text: $draft.name)
                }
                Section {
                    Stepper("Повторів: \(draft.repetitions)", value: $draft.repetitions, in: 1...50)
                } footer: {
                    if !draft.children.isEmpty {
                        Text("Усього: \(DurationFormatter.string(from: draft.totalDuration))")
                    }
                }
            }
            .navigationTitle("Блок повторів")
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
            }
        }
        .presentationDetents([.medium])
    }
}
