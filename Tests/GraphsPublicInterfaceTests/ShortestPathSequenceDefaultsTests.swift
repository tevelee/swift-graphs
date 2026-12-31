import Graphs
import Testing

struct ShortestPathSequenceDefaultsTests {
    @Test func minimumHopsNeedOnlyOutgoingEdges() {
        var opened: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            opened.append(vertex)
            return [[1, 1, 2], [3], [3], []][vertex]
        }
        let paths = graph.lazy.allShortestPaths(from: 0, to: 3)
        let iterator = paths.makeIterator()
        #expect(opened.isEmpty)
        #expect(iterator.next()?.vertices == [0, 1, 3])
        #expect(opened == [0, 1, 2])
        #expect(paths.map(\.vertices) == [[0, 1, 3], [0, 1, 3], [0, 2, 3]])
        #expect(paths.map(\.edges) == graph.allShortestPaths(from: 0, to: 3).map(\.edges))
        #expect(graph.lazy.allShortestPaths(from: 0, to: 0).map(\.vertices) == [[0]])
        #expect(Array(graph.lazy.allShortestPaths(from: 3, to: 0)).isEmpty)
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        @Test func aWeightSelectsCostInsteadOfHops() {
            let graph = WeightedGraph<Int, UInt> {
                (0, 3, 5)
                (0, 1, 1)
                (0, 2, 1)
                (1, 2, 0)
                (1, 3, 1)
                (2, 3, 1)
            }
            #expect(graph.lazy.allShortestPaths(from: 0, to: 3).map(\.vertices) == [[0, 3]])
            var found = 0
            let paths = graph.lazy.allShortestPaths(from: 0, to: 3, weight: .value).observing { event in
                if case .pathFound = event { found += 1 }
            }
            #expect(found == 0)
            #expect(Array(paths.prefix(1)).count == 1)
            #expect(found == 1)
            #expect(Set(paths.map(\.vertices)) == [[0, 1, 3], [0, 2, 3], [0, 1, 2, 3]])
            #expect(found == 4)
            #expect(paths.map(\.edges) == graph.allShortestPaths(from: 0, to: 3, weight: .value).map(\.edges))
        }
    #endif
}
