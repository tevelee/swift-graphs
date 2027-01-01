import Graphs
import Testing

struct AlgorithmResultsDemandTests {
    @Test func transformationsFollowDemandAndRestartWithTheirIterator() {
        var observed: [Int] = []
        var mapped: [Int] = []
        let numbers = AlgorithmResults<Int, Int> { observer in
            var values = (1 ... 5).makeIterator()
            return AnyIterator {
                guard let value = values.next() else { return nil }
                observer?.receive(value)
                return value
            }
        }
        let squares = numbers.observing { observed.append($0) }
            .filter { $0.isMultiple(of: 2) }
            .map { value in
                mapped.append(value)
                return value * value
            }
        #expect(observed.isEmpty && mapped.isEmpty)
        let first = Array(squares.prefix(1))
        #expect(first == [4])
        #expect(observed == [1, 2] && mapped == [2])
        #expect(Array(squares) == [4, 16])
        #expect(observed == [1, 2, 1, 2, 3, 4, 5])
        #expect(mapped == [2, 2, 4])
    }

    @Test func lazyQueriesReturnTheStrategyResultType() {
        func requireResults<T, E>(_ results: AlgorithmResults<T, E>) -> [T] {
            Array(results.prefix(1))
        }
        let graph = InlineGraph(edges: [(0, 1), (0, 2)])
        #expect(requireResults(graph.lazy.allShortestPaths(from: 0, to: 1)).first?.vertices == [0, 1])
    }
}
