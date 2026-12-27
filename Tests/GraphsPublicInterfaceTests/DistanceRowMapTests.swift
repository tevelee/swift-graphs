import Graphs
import Testing

struct DistanceRowMapTests {
    @Test func groupingDestinationsDoesNotStartAnotherSearch() throws {
        let graph = InlineGraph(edges: [(0, 1), (0, 2), (1, 3)])
        var examined: [Int] = []
        let rows = graph.distanceRows(using: .bfs().observing(.vertexExamined) { examined.append($0) })
        var iterator = rows.makeIterator()
        let firstValue = iterator.next()
        let first = try #require(firstValue)
        let visits = examined
        let stops = [2, 0, 1, 3, 9, 2]

        #expect(first.isComplete)
        #expect(stops.map(first) == [1, 0, 1, 2, nil, 1])
        #expect(stops.grouped(by: first) == [0: [0], 1: [2, 1, 2], 2: [3], nil: [9]])
        #expect(examined == visits)

        let secondValue = iterator.next()
        let second = try #require(secondValue)
        #expect(second[3] == 1)
        #expect(first[3] == 2)
        #expect(first[9] == nil)
    }

    @Test func incompleteRowsExposeOnlyTheSavedLabels() throws {
        let graph = InlineGraph(edges: [(0, 1), (1, 2)])
        let rows = graph.distanceRows(using: .bfs().stoppingAfterExpanding(1))
        var iterator = rows.makeIterator()
        let rowValue = iterator.next()
        let row = try #require(rowValue)
        #expect(!row.isComplete)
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
