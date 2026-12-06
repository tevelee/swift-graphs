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

    @Test func emptyOrderKeepsTheInitialTable() {
        let seeds = DictionaryPropertyMap<Int, Int>(defaultValue: 4)
        let totals = seeds.tabulating([]) { _, _ in
            Issue.record("An empty order should have no steps")
            return 0
        }
        #expect(totals[1] == 4)
    }
}
