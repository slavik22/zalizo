import Foundation
import Testing
@testable import Zalizo

/// Підмінений годинник — саме заради цього `WorkoutSession` залежить від протоколу `TimeSource`.
final class ManualTimeSource: TimeSource {
    var now = Date(timeIntervalSinceReferenceDate: 0)
    func advance(_ seconds: TimeInterval) { now += seconds }
}

/// Шпигун-спостерігач: записує всі події.
final class SpyObserver: WorkoutSessionObserver {
    var begun: [String] = []
    var countdowns: [Int] = []
    var phases: [SessionPhase] = []
    var finished = 0

    func session(_ session: WorkoutSession, didBegin interval: ScheduledInterval) { begun.append(interval.interval.name) }
    func session(_ session: WorkoutSession, countdown secondsLeft: Int) { countdowns.append(secondsLeft) }
    func session(_ session: WorkoutSession, didChangePhase phase: SessionPhase) { phases.append(phase) }
    func sessionDidFinish(_ session: WorkoutSession) { finished += 1 }
}

@Suite("State + Observer: сесія тренування")
struct SessionTests {
    let clock = ManualTimeSource()
    let spy = SpyObserver()
    let session: WorkoutSession

    init() {
        // A 10 c, B 5 c, A 10 c, B 5 c = 30 c
        let workout = Workout(name: "T", steps: [
            .block(RepeatBlock(name: "R", repetitions: 2, children: [
                .interval(Interval(name: "A", kind: .work, duration: 10)),
                .interval(Interval(name: "B", kind: .rest, duration: 5)),
            ])),
        ])
        session = WorkoutSession(workout: workout, clock: clock)
        session.addObserver(spy)
    }

    @Test func startsIdleAndIgnoresInvalidCommands() {
        #expect(session.phase == .idle)
        session.pause()
        session.skip()
        session.tick()
        #expect(session.phase == .idle)
        #expect(spy.phases.isEmpty)
    }

    @Test func startNotifiesFirstInterval() {
        session.start()
        #expect(session.phase == .running)
        #expect(spy.begun == ["A"])
        #expect(spy.phases == [.running])
    }

    @Test func advancesThroughIntervals() {
        session.start()
        clock.advance(12)
        session.tick()
        #expect(session.current?.interval.name == "B")
        #expect(session.remainingInCurrent == 3)
        #expect(spy.begun == ["A", "B"])
    }

    @Test func pauseFreezesTime() {
        session.start()
        clock.advance(4)
        session.pause()
        clock.advance(100)
        session.tick()
        #expect(session.phase == .paused)
        #expect(session.elapsed == 4)

        session.resume()
        clock.advance(1)
        session.tick()
        #expect(session.elapsed == 5)
        #expect(spy.phases == [.running, .paused, .running])
    }

    @Test func countdownFiresOncePerSecond() {
        session.start()
        for _ in 0..<30 { // 0…15 c кроком 0.5 c
            clock.advance(0.5)
            session.tick()
        }
        // Інтервал A закінчується на 10 c: 3, 2, 1; інтервал B (10…15): 3, 2, 1
        #expect(spy.countdowns == [3, 2, 1, 3, 2, 1])
    }

    @Test func skipJumpsToNextInterval() {
        session.start()
        clock.advance(2)
        session.skip()
        #expect(session.current?.interval.name == "B")
        #expect(session.elapsed == 10)
    }

    @Test func skipWhilePausedStaysPaused() {
        session.start()
        session.pause()
        session.skip()
        #expect(session.phase == .paused)
        #expect(session.currentIndex == 1)
    }

    @Test func finishesAtTheEnd() {
        session.start()
        clock.advance(31)
        session.tick()
        #expect(session.phase == .finished)
        #expect(session.totalProgress == 1)
        #expect(spy.finished == 1)

        // Після завершення команди ігноруються.
        session.resume()
        session.tick()
        #expect(spy.finished == 1)
    }

    @Test func skipOnLastIntervalFinishes() {
        session.start()
        clock.advance(26)
        session.tick()
        session.skip()
        #expect(session.phase == .finished)
    }

    @Test func emptyWorkoutCannotStart() {
        let empty = WorkoutSession(workout: Workout(name: "E", steps: []), clock: clock)
        empty.start()
        #expect(empty.phase == .idle)
    }

    @Test func observersAreHeldWeakly() {
        var temporary: SpyObserver? = SpyObserver()
        weak let weakRef = temporary
        session.addObserver(temporary!)
        temporary = nil
        #expect(weakRef == nil)
        session.start() // не падає на звільненому спостерігачі
    }
}
