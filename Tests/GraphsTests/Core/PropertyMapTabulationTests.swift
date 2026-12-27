import Graphs
import Testing

struct PropertyMapTabulationTests {
    @Test func eachStepReadsSeedValuesAndPreviouslyComputedResults() {
        var seeds = DictionaryPropertyMap<Int, Int>(defaultValue: 0)
        seeds[0] = 1
        var visited: [Int] = []
        let totals = seeds.tabulating(1 ... 5) { step, ways in
            visited.append(step)
            return ways(step - 1) + ways(step - 2)
        }

        #expect(visited == [1, 2, 3, 4, 5])
        #expect(totals[5] == 8)
        #expect(totals[0] == 1)
        #expect(totals[-1] == 0)
        #expect(seeds[5] == 0)
    }

    @Test func inPlaceTabulationReadsPriorWritesAndKeepsCompletedStepsOnError() {
        struct Schedule: MutablePropertyMap {
            var finish = [2, 0, 0, 99]
            subscript(job: Int) -> Int {
                get { finish[job] }
                set { finish[job] = newValue }
            }
        }
        enum Failure: Error { case cancelled }
        var schedule = Schedule()
        #expect(throws: Failure.cancelled) {
            try schedule.tabulate([1, 2, 2, 3]) { job, finish in
                guard job != 3 else { throw Failure.cancelled }
                return finish(job - 1) + finish(job) + 1
            }
        }
        #expect(schedule.finish == [2, 3, 8, 99])
    }

    @Test func tabulatingUsesTheCopySemanticsOfTheMap() {
        final class Schedule: MutablePropertyMap {
            var finish = [2, 0, 0]
            subscript(job: Int) -> Int {
                get { finish[job] }
                set { finish[job] = newValue }
            }
        }
        let original = Schedule()
        let result = original.tabulating([1, 2]) { job, finish in finish(job - 1) + 1 }
        #expect(result === original)
        #expect(original.finish == [2, 3, 4])

        enum Failure: Error { case cancelled }
        #expect(throws: Failure.cancelled) {
            _ = try original.tabulating([1, 2]) { job, finish in
                guard job != 2 else { throw Failure.cancelled }
                return finish(job) + 5
            }
        }
        #expect(original.finish == [2, 8, 4])
    }

    @Test func emptyOrderKeepsTheInitialTable() {
        let seeds = DictionaryPropertyMap<Int, Int>(defaultValue: 4)
        let totals = seeds.tabulating([]) { _, _ in
            Issue.record("An empty order should have no steps")
            return 0
        }
        #expect(totals[1] == 4)
    }
}
