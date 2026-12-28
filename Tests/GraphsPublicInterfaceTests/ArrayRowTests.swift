import Graphs
import Testing

struct ArrayRowTests {
    // Each array supports repeated iteration. Requesting it from the graph
    // a second time consumes a different (empty) batch.
    final class Input: BidirectionalGraph, VertexListGraph {
        let edges: [(Int, Int)]
        private(set) var outgoing: Set<Int> = []
        private(set) var incoming: Set<Int> = []
        private(set) var reopened = false

        init(edges: [(Int, Int)] = [(1, 0), (1, 2), (2, 0)]) {
            self.edges = edges
        }

        var vertexCount: Int { 3 }
        func vertices() -> [Int] { [0, 1, 2] }
        func source(of edge: Int) -> Int? { edges[edge].0 }
        func destination(of edge: Int) -> Int? { edges[edge].1 }

        func outgoingEdges(of v: Int) -> [Int] {
            guard outgoing.insert(v).inserted else {
                reopened = true
                return []
            }
            return edges.indices.filter { edges[$0].0 == v }
        }

        func incomingEdges(of v: Int) -> [Int] {
            guard incoming.insert(v).inserted else {
                reopened = true
                return []
            }
            return edges.indices.filter { edges[$0].1 == v }
        }
    }

    @Test(arguments: [false, true])
    func lookupAndTraversalKeepTheFirstParallelEdgeAcrossReversal(reversed: Bool) {
        let input = Input(edges: [(1, 0), (1, 2), (1, 0), (2, 1)])
        let visible = input.filterEdges { $0 != 1 }
        if reversed {
            let cache = visible.reversed().memoized(capacity: 1)
            #expect(cache.edge(from: 0, to: 1) == 0)
            #expect(cache.incomingEdges(of: 1) == [0, 2])
            #expect(cache.edge(from: 0, to: 1) == 0)
            #expect(cache.outgoingEdges(of: 1) == [3])
        } else {
            let cache = visible.memoized(capacity: 1)
            #expect(cache.edge(from: 1, to: 0) == 0)
            #expect(cache.outgoingEdges(of: 1) == [0, 2])
            #expect(cache.edge(from: 1, to: 0) == 0)
            #expect(cache.incomingEdges(of: 1) == [3])
        }
        #expect(input.outgoing == [1])
        #expect(input.incoming == [1])
        #expect(!input.reopened)
    }

    @Test func aFilteredLookupLeavesTheOriginalEdgesForTraversal() {
        let input = Input()
        let graph = input.filterEdges { $0 != 2 }.memoized()
        #expect(graph.edge(from: 1, to: 0) == 0)
        #expect(graph.edge(from: 1, to: 2) == 1)
        #expect(graph.outgoingEdges(of: 1) == [0, 1])
        #expect(!input.reopened)
    }

    @Test(arguments: [false, true])
    func filteringOneDirectionKeepsTheOppositeInput(incomingFirst: Bool) {
        let input = Input()
        let graph = input.undirected().filterEdges { !$0.flipped }.memoized()
        if incomingFirst { #expect(graph.incomingEdges(of: 2).map(\.base) == [1]) }
        #expect(graph.outgoingEdges(of: 2).map(\.base) == [2])
        #expect(graph.incomingEdges(of: 2).map(\.base) == [1])
        #expect(!input.reopened)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    extension ArrayRowTests {
        @Test func aLaterLandmarkCannotHideTheCheaperRoute() {
            // 1 → 0 costs 6. The route 1 → 2 → 0 costs 2 + 1.
            let weight = CostDefinition<Input, UInt>.edge { [6, 2, 1][$0] }
            let input = Input()
            let index = input.landmarks([0, 2, 1, 2], weight: weight)
            #expect(index.landmarks == [0, 2, 1])
            #expect(!input.reopened)

            // Supply a fresh pass over the same graph for the query.
            let network = Input()
            let estimate = index.heuristic(to: 0)
            #expect(estimate.estimatedCost(2, network) == 1)
            let path = network.shortestPath(from: 1, to: 0, using: .aStar(weight: weight, heuristic: estimate))
            #expect(path?.vertices == [1, 2, 0])
        }

        @Test func bothDirectionsShareSinglePassInputDuringSelection() {
            let input = Input()
            let network = input.undirected().filterEdges { $0.base != 0 }
            let index = network.landmarks(count: 3, weight: .unit)
            #expect(index.landmarks == [0, 1, 2])
            #expect(!input.reopened)
            for goal in 0 ..< 3 {
                let h = index.heuristic(to: goal)
                let distances = [[0, 2, 1], [2, 0, 1], [1, 1, 0]]
                for vertex in 0 ..< 3 {
                    #expect(h.estimatedCost(vertex, network) == UInt(distances[vertex][goal]))
                }
            }
        }
    }
#endif

extension ArrayRowTests {
    @Test(arguments: [false, true], [false, true])
    func nestedLookupRefreshesTheInnerRow(reverse: Bool, missing: Bool) {
        let input = Input()
        let inner = input.filterVertices { _ in true }.memoized(capacity: 2)
        #expect(inner.outgoingEdges(of: 1) == [0, 1])
        #expect(inner.outgoingEdges(of: 2) == [2])

        let target = missing ? 1 : 0
        let match = reverse ? inner.reversed().memoized().edge(from: target, to: 1) : inner.memoized().edge(from: 1, to: target)
        #expect(match == (missing ? nil : 0))

        // The lookup read vertex 1 most recently. Adding 0 must evict 2.
        #expect(inner.outgoingEdges(of: 0).isEmpty)
        #expect(inner.outgoingEdges(of: 1) == [0, 1])
        #expect(!input.reopened)
    }

    @Test func nestedLookupKeepsBothOrientationsOfTheInnerVertex() {
        let input = Input()
        let inner = input.undirected().filterEdges { !$0.flipped }.memoized(capacity: 2)
        #expect(inner.outgoingEdges(of: 2).map(\.base) == [2])
        #expect(inner.incomingEdges(of: 2).map(\.base) == [1])
        _ = inner.outDegree(of: 0)
        #expect(inner.memoized().edge(from: 2, to: 0)?.base == 2)
        _ = inner.outDegree(of: 1)
        #expect(inner.incomingEdges(of: 2).map(\.base) == [1])
        #expect(inner.outgoingEdges(of: 2).map(\.base) == [2])
        #expect(!input.reopened)
    }
}
