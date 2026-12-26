import Graphs
import Testing

struct CliqueResultTests {
    @Test func eachMemberCountsOnceWithinItsClique() {
        let result = CliqueDetectionResult(cliques: [[3, 1, 3, 1], [1, 2, 4], [5, 5]])
        #expect(result.cliques == [[3, 1], [1, 2, 4], [5]])
        #expect(result.contains(clique: [1, 3]))
        #expect(!result.contains(clique: [1, 2]))
        #expect(result.cliques(ofSize: 2) == [[3, 1]])
        #expect(result.cliques(containing: 1) == [[3, 1], [1, 2, 4]])
        #expect(result.maximumCliqueSize == 3)
        #expect(result.maximumCliques == [[1, 2, 4]])
    }

    @Test func equalityCountsHowOftenEachCliqueWasReported() {
        let first = CliqueDetectionResult(cliques: [[1, 2], [2, 1], [2, 3]])
        let reordered = CliqueDetectionResult(cliques: [[3, 2], [1, 2], [1, 2]])
        let second = CliqueDetectionResult(cliques: [[1, 2], [2, 3], [3, 2]])
        #expect(first.cliqueCount == 3)
        #expect(first.cliques(containing: 1).count == 2)
        #expect(second.cliques(containing: 1).count == 1)
        #expect(first == reordered)
        #expect(first != second)
        #expect(Set([first, reordered, second]).count == 2)
    }
}
