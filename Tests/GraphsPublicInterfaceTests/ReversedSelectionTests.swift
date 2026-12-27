import Graphs
import Testing

struct ReversedSelectionTests {
    private final class Input: BidirectionalGraph, TopologicallyOrderedGraph {
        let topologicalOrder = [0, 1, 2, 3]
        let arcs = [(0, 1), (0, 2), (0, 1), (1, 3), (2, 3)]
        var opened: [Int] = []
        var entered: [Int] = []
        var comparisons = 0
        var cancelSort = false

        func vertices() -> [Int] { [2, 0, 1, 3] }
        func source(of edge: Int) -> Int? { arcs[edge].0 }
        func destination(of edge: Int) -> Int? { arcs[edge].1 }

        func outgoingEdges(of vertex: Int) -> [Int] {
            defer { opened.append(vertex) }
            return opened.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].0 == vertex }
        }

        func incomingEdges(of vertex: Int) -> [Int] {
            defer { entered.append(vertex) }
            return entered.contains(vertex) ? [] : arcs.indices.filter { arcs[$0].1 == vertex }
        }

        func reversedSelection() -> ReversedGraphView<OrderedIncidences<InducedSubgraph<Input>>> {
            induced(by: vertices()).orderingOutgoingEdges {
                self.comparisons += 1
                if self.cancelSort { withUnsafeCurrentTask { $0?.cancel() } }
                return $0 > $1
            }.reversed()
        }
    }

    private func check<G: BidirectionalGraph<Int, Int> & EdgeListGraph>(
        _ result: G,
        input: Input,
        reduced: Bool = false
    ) {
        // The sort affects incoming traversal after reversal. The selection still
        // lists edges by the original source, beginning with vertex 2.
        let expected = reduced ? [4, 0, 1, 3] : [4, 0, 1, 2, 3]
        let incoming = reduced ? [1, 0] : [2, 1, 0]
        #expect(Array(result.edges()) == expected)
        #expect(Array(result.outgoingEdges(of: 3)) == [3, 4])
        #expect(Array(result.incomingEdges(of: 0)) == incoming)
        let work = input.comparisons
        #expect(Array(result.reversed().outgoingEdges(of: 0)) == incoming)
        #expect(Array(result.edges()) == expected)
        #expect(input.comparisons == work)
        #expect(input.opened.sorted() == [0, 1, 2, 3])
        #expect(input.entered.sorted() == [0, 1, 2, 3])
    }

    @Test func tiedPredecessorsReuseTheIncomingOrder() throws {
        let input = Input()
        let graph = input.reversedSelection()
        let paths = graph.shortestPaths(from: 3, using: .bfs().recordingAllPredecessors())
        let result = try #require(paths.predecessorSubgraph(to: 0, in: graph))
        check(result, input: input)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
        @Test func criticalPathsReuseTheIncomingOrder() throws {
            let input = Input()
            let graph = input.reversedSelection()
            let result = try #require(graph.longestPathSubgraph(from: 3, to: 0, weight: .uniform(1)))
            check(result, input: input)
            #expect(result.reversed().pathCounts(from: 0)?[3] == 3)
            let repeated = try #require(result.longestPathSubgraph(from: 3, to: 0, weight: .uniform(1)))
            check(repeated, input: input)
        }

        @MainActor
        @Test func cancellingTheFirstIncomingSortKeepsTheOriginalRowForRetry() async throws {
            let input = Input()
            let graph = try input.reversedSelection().withTaskCancellation { $0 }
            let result = try #require(graph.longestPathSubgraph(from: 3, to: 0, weight: .uniform(1)))
            #expect(Array(result.edges()) == [4, 0, 1, 2, 3])
            #expect(input.comparisons == 0)
            await Task { @MainActor in
                input.cancelSort = true
                #expect(Array(result.incomingEdges(of: 0)).isEmpty)
                #expect(Task.isCancelled)
                #expect(input.comparisons == 1)
            }.value
            input.cancelSort = false
            check(result, input: input)
        }

        @Test func reductionReusesTheIncomingOrder() throws {
            let input = Input()
            let graph = input.reversedSelection()
            let result = try #require(graph.transitiveReduction())
            check(result, input: input, reduced: true)
            #expect(result.reversed().pathCounts(from: 0)?[3] == 2)
            let repeated = try #require(result.transitiveReduction())
            check(repeated, input: input, reduced: true)
        }
    #endif
}
