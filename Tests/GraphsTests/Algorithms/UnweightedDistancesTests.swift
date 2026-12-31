import Graphs
import Testing

private struct UnweightedDistancesTests {
    @Test func distancesCountEdgesInTheReachableComponent() {
        var graph = AdjacencyList()
        let start = graph.addVertex()
        let left = graph.addVertex()
        let right = graph.addVertex()
        let finish = graph.addVertex()
        let isolated = graph.addVertex()
        graph.addEdge(from: start, to: start)
        graph.addEdge(from: start, to: left)
        graph.addEdge(from: start, to: right)
        graph.addEdge(from: left, to: right)
        graph.addEdge(from: right, to: start)
        graph.addEdge(from: right, to: finish)

        let expected = [start: 0, left: 1, right: 1, finish: 2]
        #expect(graph.unweightedDistances(from: start) == expected)
        #expect(graph.shortestDistances(from: start, using: .bfs()) == expected)
        #expect(graph.unweightedDistances(from: isolated) == [isolated: 0])
        #expect(graph.unweightedDistance(from: start, to: finish) == 2)
        #expect(graph.unweightedDistance(from: isolated, to: finish) == nil)
    }

    @Test func multipleSourcesUseOneFrontierAndTheCallersMapForDiscovery() {
        struct Site { let id: Int }
        struct Hops: MutablePropertyMap {
            var values: [Int?] = Array(repeating: nil, count: 6)
            subscript(site: Site) -> Int? {
                get { values[site.id] }
                set { values[site.id] = newValue }
            }
        }
        let links = [[1], [2], [3], [4], [1], []]
        var expanded: [Int] = []
        let routes = LazyIncidenceGraph { (site: Site) in
            expanded.append(site.id)
            return links[site.id].map(Site.init(id:))
        }
        var distances = Hops()
        routes.fromAnyOf([]).unweightedDistances(storingIn: &distances)
        #expect(expanded.isEmpty)
        #expect(distances.values.allSatisfy { $0 == nil })

        let depots = [0, 3, 0].lazy.map(Site.init(id:))
        routes.fromAnyOf(depots).unweightedDistances(storingIn: &distances)
        #expect(distances.values == [0, 1, 2, 0, 1, nil])
        #expect(expanded.sorted() == [0, 1, 2, 3, 4])
    }

    @Test func multipleSourcesReturnDefaultAndCallerSelectedStorage() {
        let routes = InlineGraph(edges: [(0, 1), (1, 2), (3, 2)])
        #expect(routes.fromAnyOf([]).unweightedDistances().isEmpty)
        #expect(routes.fromAnyOf([3, 0]).unweightedDistances() == [3: 0, 0: 0, 2: 1, 1: 1])
        let empty = IndexedPropertyMap(count: 4, repeating: Int?.none)
        var distances = empty
        routes.fromAnyOf([1, 3]).unweightedDistances(storingIn: &distances)
        #expect([0, 1, 2, 3].map { distances[$0] } == [nil, 0, 1, 0])
        #expect(empty[1] == nil)
    }

    @Test func pointQueryStopsAsSoonAsItDiscoversTheDestination() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return vertex == 0 ? [1, 2] : [3]
        }

        #expect(graph.unweightedDistance(from: 0, to: 0) == 0)
        #expect(expanded.isEmpty)
        #expect(graph.unweightedDistance(from: 0, to: 2) == 1)
        #expect(expanded == [0])
    }

    @Test func configuredSearchRecordsDepthsAlongAllowedEdges() {
        let edges = [0: [1, 2, 3], 1: [2], 2: [0]]
        let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
        let empty = DictionaryPropertyMap<Int, Int?>(defaultValue: nil)
        var examined: [Int] = []
        var distances = empty
        graph.shortestDistances(
            from: 0,
            storingIn: &distances,
            using: .bfs()
                .allowingTraversal { $0.from != 0 || $0.to == 1 }
                .observing(.vertexExamined) { examined.append($0) }
        )

        #expect([0, 1, 2, 3].map { distances[$0] } == [0, 1, 2, nil])
        #expect(examined == [0, 1, 2])
        #expect(empty[0] == nil)
    }

    @Test func endpointPoliciesReconsiderRejectedVerticesAndSkipDiscoveredOnes() {
        let edges = [0: [0, 1, 2, 3], 1: [2], 2: [0]]
        let graph = LazyIncidenceGraph { (vertex: Int) in edges[vertex, default: []] }
        var permittedSources: [Int] = []
        let distances = graph.shortestDistances(
            from: 0,
            using: .bfs()
                .allowingTraversal { _, to in to != 3 }
                .allowingTraversal { from, to in
                    permittedSources.append(from)
                    return from != 0 || to != 2
                }
        )

        #expect(distances == [0: 0, 1: 1, 2: 2])
        #expect(permittedSources == [0, 0, 1])
    }

    @Test func endpointDistanceStopsAtDiscoveryUnlessObserved() {
        var expanded: [Int] = []
        let graph = LazyIncidenceGraph { (vertex: Int) -> [Int] in
            expanded.append(vertex)
            return vertex == 0 ? [1, 2] : []
        }
        let allows: (Int, Int) -> Bool = { _, to in to != 1 }

        #expect(graph.shortestDistance(from: 0, to: 2, using: .bfs().allowingTraversal(allows)) == 1)
        #expect(expanded == [0])

        var examined: [Int] = []
        let distances = graph.shortestDistances(
            from: 0,
            using: .bfs().allowingTraversal(allows).observing(.vertexExamined) { examined.append($0) }
        )
        #expect(distances == [0: 0, 2: 1])
        #expect(examined == [0, 2])
    }

    @Test func mixedPoliciesKeepTheirOrderAndSearchContext() {
        let graph = LazyIncidenceGraph { (vertex: Int) in vertex < 3 ? [vertex + 1, 5] : [] }
        var depths: [Int] = []
        var destinations: [Int] = []
        var finished: [Int] = []
        let distances = graph.shortestDistances(
            from: 0,
            using: .bfs()
                .allowingTraversal { _, to in to != 5 }
                .allowingTraversal { step in
                    depths.append(step.context.depth())
                    return step.context.depth() < 2
                }
                .allowingTraversal { _, to in
                    destinations.append(to)
                    return true
                }
                .observing { event in
                    if case .vertexFinished(let vertex) = event { finished.append(vertex) }
                }
        )

        #expect(distances == [0: 0, 1: 1, 2: 2])
        #expect(depths == [0, 1, 2])
        #expect(destinations == [1, 2])
        #expect(finished == [0, 1, 2])
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
        @Test func gridDistancesUseTheGivenMapAndRespectFilteredEdges() {
            let grid = GridGraph(width: 4, height: 2)
            let track = grid.filterVertices { $0.x != 2 }
            let start = GridGraph.Vertex(x: 0, y: 1)
            let empty = grid.vertexMap(repeating: Int?.none)
            var distances = empty
            track.unweightedDistances(from: start, storingIn: &distances)

            #expect(distances[start] == 0)
            #expect(distances[.init(x: 1, y: 0)] == 2)
            #expect(distances[.init(x: 3, y: 1)] == nil)
            var reached = empty
            #expect(track.unweightedDistance(from: start, to: .init(x: 1, y: 0), storingIn: &reached) == 2)
            var isolated = empty
            #expect(track.unweightedDistance(from: start, to: .init(x: 3, y: 1), storingIn: &isolated) == nil)
            #expect(empty[start] == nil)
        }
    #endif
}
