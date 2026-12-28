import Graphs
import Testing

struct IncomingEdgeIndexTests {
    private struct Ride: EdgeProtocol {
        let source: Int
        let destination: Int
        let minutes: Int
    }

    @Test func reverseSearchReusesRowsAndOriginalEdges() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (source: Int) -> [Ride] in
            expanded.append(source)
            switch source {
                case 0: return [Ride(source: 0, destination: 1, minutes: 8), Ride(source: 0, destination: 1, minutes: 3)]
                case 1: return [Ride(source: 1, destination: 1, minutes: 1)]
                case 2: return [Ride(source: 2, destination: 0, minutes: 5)]
                default: return []
            }
        }.withVertices([1, 0, 3, 2])
        let indexed = graph.indexingIncomingEdges()
        #expect(indexed.vertices() == [1, 0, 3, 2])
        #expect(indexed.incomingEdges(of: 1).map(\.minutes) == [1, 8, 3])
        #expect(Array(indexed.predecessors(of: 1)) == [1, 0, 0])
        #expect(indexed.inDegree(of: 1) == 3)
        #expect(indexed.incomingEdges(of: 3).isEmpty)
        #expect(indexed.reversed().unweightedDistances(from: 1) == [0: 1, 1: 0, 2: 2])
        #expect(expanded == [1, 0, 3, 2])
        #expect(indexed.degree(of: 1) == 4)
        #expect(indexed.outgoingEdges(of: 0).map(\.minutes) == [8, 3])
    }

    @Test func repeatedVerticesKeepEachRowOnceAndEveryParallelIncidence() {
        var expanded: [Int] = []
        let listing = [1, 0, 1, 2, 0, 2]
        let graph = LazyIncidenceGraph { (source: Int) -> [Int] in
            expanded.append(source)
            return [[1, 1], [1], []][source]
        }.withVertices(listing)
        let indexed = graph.indexingIncomingEdges()

        #expect(indexed.vertices() == listing)
        #expect(indexed.inDegree(of: 1) == 3)
        #expect(Array(indexed.reversed().successors(of: 1)) == [1, 0, 0])
        #expect(expanded == [1, 0, 2])
    }

    @Test func everyThreeVertexDirectedGraphAgreesWithForwardSearch() {
        for mask in 0 ..< 512 {
            let graph = LazyIncidenceGraph { (u: Int) -> [Int] in
                (0 ..< 3).filter { v in mask & (1 << (3 * u + v)) != 0 }
            }.withVertices(0 ..< 3)
            let reverse = graph.indexingIncomingEdges().reversed()
            for v in graph.vertices() {
                let toV = reverse.unweightedDistances(from: v)
                for u in graph.vertices() {
                    #expect(toV[u] == graph.unweightedDistances(from: u)[v], "mask \(mask), \(u) -> \(v)")
                }
            }
        }
    }

    @Test func preservesUndirectedLoopsAndLogicalEdges() {
        let roads = WeightedGraph<Int, Int> {
            (0, 1, 4)
            (0, 0, 5)
        }.undirected().indexingIncomingEdges()
        #expect(roads.edgeCount == 2)
        #expect(roads.inDegree(of: 0) == 3)
        #expect(roads.degree(of: 0) == 3)
        #expect(Set(roads.incomingEdges(of: 0).map(roads.edgeIdentity)) == Set(roads.edges().map(roads.edgeIdentity)))
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func bothSearchesShareSinglePassRowsWithTheIndex() {
            var reads: [Int] = []
            let routes = LazyIncidenceGraph { (source: Int) -> [Ride] in
                let repeated = reads.contains(source)
                reads.append(source)
                if repeated { return [] }
                switch source {
                    case 0: return [Ride(source: 0, destination: 1, minutes: 2), Ride(source: 0, destination: 2, minutes: 10)]
                    case 1: return [Ride(source: 1, destination: 2, minutes: 2)]
                    default: return []
                }
            }

            let indexed = routes.withVertices(0 ... 2).memoized().indexingIncomingEdges()
            let direct = indexed.shortestPath(from: 0, to: 2, using: .bidirectionalBFS())
            let fastest = indexed.shortestPath(from: 0, to: 2, using: .bidirectionalDijkstra(weight: .edge { UInt($0.minutes) }))
            #expect(direct?.vertices == [0, 2])
            #expect(fastest?.vertices == [0, 1, 2])
            #expect(indexed.shortestPath(from: 2, to: 0, using: .bidirectionalBFS()) == nil)
            #expect(reads == [0, 1, 2])
        }

        @Test func bidirectionalSearchUsesOriginalCosts() {
            let graph = LazyIncidenceGraph { (u: Int) in [[1, 2], [2], []][u] }.withVertices(0 ... 2)
            let indexed = graph.indexingIncomingEdges()
            let cost = indexed.costFromBase(.edge { $0.destination - $0.source == 2 ? 9 : 1 })
            let path = indexed.shortestPath(from: 0, to: 2, using: .bidirectionalDijkstra(weight: .nonnegative(cost)))
            #expect(path?.vertices == [0, 1, 2])
        }
    #endif
}
