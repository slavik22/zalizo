import Foundation
import Testing
@testable import Zalizo

private func interval(_ name: String, _ seconds: TimeInterval, _ kind: IntervalKind = .work) -> WorkoutNode {
    .interval(Interval(name: name, kind: kind, duration: seconds))
}

@Suite("Composite: дерево тренування")
struct CompositeTests {

    @Test func leafDuration() {
        #expect(interval("A", 30).totalDuration == 30)
        #expect(interval("A", 30).intervalCount == 1)
    }

    @Test func nestedBlocksMultiplyDuration() {
        // 2 × [10, 3 × [5]] = 2 × (10 + 15) = 50
        let inner = WorkoutNode.block(RepeatBlock(name: "Inner", repetitions: 3, children: [interval("B", 5)]))
        let outer = WorkoutNode.block(RepeatBlock(name: "Outer", repetitions: 2, children: [interval("A", 10), inner]))
        #expect(outer.totalDuration == 50)
        #expect(outer.intervalCount == 8)
    }

    @Test func emptyBlockHasZeroDuration() {
        let block = WorkoutNode.block(RepeatBlock(name: "", repetitions: 5, children: []))
        #expect(block.totalDuration == 0)
        #expect(block.title == "Блок")
    }

    @Test func intervalTitleFallsBackToKind() {
        #expect(interval("", 10, .rest).title == "Відпочинок")
    }
}

@Suite("Visitor: розклад і експорт")
struct VisitorTests {

    @Test func scheduleUnrollsRepetitionsInOrder() {
        let workout = Workout(name: "T", steps: [
            interval("Warm", 60, .warmup),
            .block(RepeatBlock(name: "R", repetitions: 2, children: [interval("Work", 20), interval("Rest", 10, .rest)])),
        ])
        let schedule = workout.schedule()

        #expect(schedule.map(\.interval.name) == ["Warm", "Work", "Rest", "Work", "Rest"])
        #expect(schedule.map(\.startOffset) == [0, 60, 80, 90, 110])
        #expect(schedule.map(\.index) == [0, 1, 2, 3, 4])
        #expect(schedule[0].roundLabel == nil)
        #expect(schedule[3].roundLabel == "R · раунд 2/2")
        #expect(schedule.last?.endOffset == workout.totalDuration)
    }

    @Test func innermostBlockGivesRoundLabel() {
        let workout = Workout(name: "T", steps: [
            .block(RepeatBlock(name: "Outer", repetitions: 2, children: [
                .block(RepeatBlock(name: "Inner", repetitions: 3, children: [interval("X", 1)])),
            ])),
        ])
        let labels = workout.schedule().map(\.roundLabel)
        #expect(labels.count == 6)
        #expect(labels[4] == "Inner · раунд 2/3")
    }

    @Test func zeroDurationIntervalsAreSkipped() {
        let workout = Workout(name: "T", steps: [interval("Zero", 0), interval("A", 5)])
        #expect(workout.schedule().count == 1)
    }

    @Test func textExportIsIndented() {
        let workout = Workout(name: "T", steps: [
            .block(RepeatBlock(name: "R", repetitions: 2, children: [interval("A", 75)])),
        ])
        let text = workout.exportText()
        #expect(text.contains("↻ R ×2"))
        #expect(text.contains("    • A — 1:15"))
    }
}

@Suite("Редагування дерева")
struct TreeEditingTests {

    private func sample() -> (steps: [WorkoutNode], blockID: UUID, innerID: UUID, leafID: UUID) {
        let leaf = Interval(name: "Leaf", kind: .work, duration: 10)
        let inner = RepeatBlock(name: "Inner", repetitions: 2, children: [.interval(leaf)])
        let block = RepeatBlock(name: "Block", repetitions: 3, children: [interval("First", 5), .block(inner)])
        return ([interval("Root", 30), .block(block)], block.id, inner.id, leaf.id)
    }

    @Test func findsDeepNode() {
        let s = sample()
        #expect(s.steps.find(id: s.leafID)?.title == "Leaf")
    }

    @Test func appendsIntoNestedBlock() {
        var s = sample()
        let ok = s.steps.append(interval("New", 7), toBlock: s.innerID)
        #expect(ok)
        guard case .block(let inner)? = s.steps.find(id: s.innerID) else { Issue.record("no block"); return }
        #expect(inner.children.map(\.title) == ["Leaf", "New"])
    }

    @Test func appendToUnknownBlockFails() {
        var s = sample()
        let ok = s.steps.append(interval("New", 7), toBlock: UUID())
        #expect(!ok)
    }

    @Test func updatesDeepNode() {
        var s = sample()
        var leaf = Interval(name: "Renamed", kind: .rest, duration: 99)
        leaf.id = s.leafID
        let ok = s.steps.update(.interval(leaf))
        #expect(ok)
        #expect(s.steps.find(id: s.leafID)?.totalDuration == 99)
    }

    @Test func removesDeepNode() {
        var s = sample()
        let before = s.steps.outline().count
        let ok = s.steps.remove(id: s.leafID)
        #expect(ok)
        #expect(s.steps.find(id: s.leafID) == nil)
        #expect(s.steps.outline().count == before - 1)
    }

    @Test func movesWithinSiblingsOnly() {
        var s = sample()
        let ok = s.steps.move(id: s.innerID, by: -1)
        #expect(ok)
        guard case .block(let block)? = s.steps.find(id: s.blockID) else { Issue.record("no block"); return }
        #expect(block.children.first?.id == s.innerID)
        let again = s.steps.move(id: s.innerID, by: -1)
        #expect(!again) // вже перший
    }

    @Test func outlineHasDepthAndParent() {
        let s = sample()
        let outline = s.steps.outline()
        #expect(outline.map(\.depth) == [0, 0, 1, 1, 2])
        #expect(outline.last?.parentID == s.innerID)
    }
}

@Suite("Prototype, Factory, Codable")
struct ModelTests {

    @Test func duplicateHasNewIDsAndSameStructure() {
        let original = WorkoutTemplate.hiit.make()
        let copy = original.duplicated()

        #expect(copy.id != original.id)
        #expect(copy.totalDuration == original.totalDuration)
        #expect(copy.name == "HIIT коло (копія)")
        let originalIDs = Set(original.steps.outline().map(\.id))
        let copyIDs = Set(copy.steps.outline().map(\.id))
        #expect(originalIDs.isDisjoint(with: copyIDs))
    }

    @Test(arguments: [
        (WorkoutTemplate.demo, 30.0),
        (.tabata, 360.0),
        (.hiit, 180.0 + 3 * 240 + 120),
        (.emom, 600.0),
    ])
    func templateDurations(template: WorkoutTemplate, expected: TimeInterval) {
        #expect(template.make().totalDuration == expected)
    }

    @Test func codableRoundTrip() throws {
        let workout = WorkoutTemplate.hiit.make()
        let data = try JSONEncoder().encode(workout)
        let decoded = try JSONDecoder().decode(Workout.self, from: data)
        #expect(decoded == workout)
    }

    @Test func durationFormatting() {
        #expect(DurationFormatter.string(from: 5) == "0:05")
        #expect(DurationFormatter.string(from: 75) == "1:15")
        #expect(DurationFormatter.string(from: 3725) == "1:02:05")
        #expect(DurationFormatter.countdown(from: 2.1) == "0:03")
    }
}

@Suite("WorkoutLibrary + Repository")
struct LibraryTests {

    @Test func createMutateDelete() {
        let repository = InMemoryRepository<Workout>()
        let library = WorkoutLibrary(repository: repository)

        let workout = library.create(from: .tabata)
        library.mutate(workout.id) { $0.name = "Моя табата" }
        #expect(library.workout(id: workout.id)?.name == "Моя табата")

        // Нова бібліотека з тим самим репозиторієм бачить збережені дані.
        #expect(WorkoutLibrary(repository: repository).workouts.first?.name == "Моя табата")

        library.delete(workout)
        #expect(library.workouts.isEmpty)
    }
}
