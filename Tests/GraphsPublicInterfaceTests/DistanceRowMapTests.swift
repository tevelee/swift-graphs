import Graphs
import Testing

struct DistanceRowMapTests {
    @Test func groupingDestinationsDoesNotStartAnotherSearch() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3)])
        var examined: [Int] = []
        let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs().observing(.vertexExamined) { examined.append($0) })
        var iterator = rows.makeIterator()
        let firstValue = iterator.next()
        let first = try #require(firstValue)
        let visits = examined
        let stops = [2, 0, 1, 3, 9, 2]

        #expect(first.isComplete)
        #expect(stops.map(first) == [1, 0, 1, 2, nil, 1])
        #expect(stops.compactMap(first) == [1, 0, 1, 2, 1])
        #expect(stops.grouped(by: first) == [0: [0], 1: [2, 1, 2], 2: [3], nil: [9]])
        #expect(examined == visits)

        let secondValue = iterator.next()
        let second = try #require(secondValue)
        #expect(second[3] == 1)
        #expect(first[3] == 2)
        #expect(first[9] == nil)
    }

    @Test func goalQueriesReuseTheSavedRow() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3)])
        var examined: [Int] = []
        let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs().observing(.vertexExamined) { examined.append($0) })
        var iterator = rows.makeIterator()
        let first = iterator.next()
        let row = try #require(first)
        let visits = examined
        var tested: [Int] = []
        let closest = row.closestVertex { vertex in
            tested.append(vertex)
            return vertex >= 2
        }
        #expect(closest == 2)
        #expect(tested.sorted() == [0, 1, 2, 3])
        #expect(row.shortestDistance { $0 >= 2 } == 1)
        #expect(row.closestVertex { $0 == 9 } == nil)
        #expect(row.shortestDistance { $0 == 9 } == nil)
        #expect(examined == visits)
        #expect(iterator.next()?.source == 1)
    }

    @Test func goalQueriesOnlyRequireComparableLabels() {
        let row = DistanceRow<Int?, String>(source: 0, distances: [0: "b", 1: "a", 2: "a", nil: "c"], isComplete: true)
        let tied = row.closestVertex { _ in true }
        #expect(tied == 1 || tied == 2)
        #expect(row.shortestDistance { _ in true } == "a")
        #expect(row.closestVertex { $0 == nil } == .some(nil))
        #expect(row.closestVertex { $0 == 3 } == nil)
    }

    @Test func incompleteRowsExposeOnlyTheSavedLabels() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let rows = graph.lazy.shortestDistancesForAllPairs(repeating: .bfs().stoppingAfterExpanding(1))
        var iterator = rows.makeIterator()
        let rowValue = iterator.next()
        let row = try #require(rowValue)
        #expect(!row.isComplete)
        #expect(row.closestVertex { _ in true } == 0)
        #expect(row.shortestDistance { _ in true } == 0)
        #expect(row.shortestDistance { $0 != 0 } == nil)
        #expect(row[0] == 0)
        #expect(row[1] == nil)
        #expect([0, 1, 2].map(row) == [0, nil, nil])
    }

    @Test func aStoredNilIsDistinctFromAMissingDestination() {
        let row = DistanceRow<Int?, String?>(source: nil, distances: [nil: "start", 1: nil], isComplete: true)
        let stops: [Int?] = [nil, 1, 2]
        let labels: [String??] = [.some("start"), .some(nil), nil]
        #expect(stops.map(row) == labels)
        #expect(row[1] == .some(nil))
        #expect(row[2] == nil)
    }
}
