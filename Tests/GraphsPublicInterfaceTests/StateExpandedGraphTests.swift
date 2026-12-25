#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import Graphs
    import Testing

    private enum Minutes: EdgeProperty { static let defaultValue: UInt = 0 }
    private enum Label: VertexProperty { static let defaultValue = "" }

    struct StateExpandedGraphTests {
        @Test func aKeyChangesWhichDoorsAreOpen() throws {
            let rooms = InlineGraph(edges: [("Hall", "Exit"), ("Hall", "Key"), ("Key", "Hall")])
            let maze = rooms.expanded(initialState: false) { hasKey, edge in
                if edge.destination == "Exit" && !hasKey { return nil }
                return hasKey || edge.destination == "Key"
            }
            let start = maze.start(at: "Hall")
            let path = try #require(maze.shortestPath(from: start, until: { $0.vertex == "Exit" }, using: .bfs()))
            #expect(path.vertices.map(\.vertex) == ["Hall", "Key", "Hall", "Exit"])
            #expect(path.vertices.map(\.state) == [false, true, true, true])
            #expect(Set(path.vertices).count == 4)
            #expect(maze.outDegree(of: start) == 1)
            #expect(maze.outDegree(of: path.vertices[2]) == 2)
            #expect(maze.edge(from: start, to: path.destination) == nil)
            #expect(maze.edge(from: path.vertices[2], to: path.destination) == path.edges.last)
            #expect(maze.source(of: path.edges[1]) == path.vertices[1])
            #expect(maze.destination(of: path.edges[1]) == path.vertices[2])
            #expect(maze.traverse(from: start, using: .dfs()).vertices.contains(path.destination))
        }

        @Test func emptyAndIsolatedRowsNeverTransition() {
            var rooms = InlineGraph<Int, SimpleEdge<Int>>()
            var calls = 0
            let empty = rooms.expanded(initialState: false) { key, _ in
                calls += 1
                return key
            }
            #expect(empty.outDegree(of: empty.start(at: 0)) == 0)
            rooms.addVertex(0)
            let isolated = rooms.expanded(initialState: false) { key, _ in
                calls += 1
                return key
            }
            let start = isolated.start(at: 0)
            #expect(isolated.search(from: start, using: .bfs()).map(\.currentVertex) == [start])
            #expect(isolated.shortestPath(from: start, to: .init(vertex: 0, state: true), using: .bfs()) == nil)
            #expect(calls == 0)
        }

        @Test func expansionFollowsTheBaseViewsOrientation() throws {
            let road = WeightedGraph<Int, UInt> { (0, 1, 7) }
            let reversed = road.reversed()
            let backwards = reversed.expanded(initialState: false) { _, edge in
                reversed.destination(of: edge) == 0
            }
            let step = try #require(backwards.outgoingEdges(of: backwards.start(at: 1)).first { _ in true })
            #expect(step.destination == .init(vertex: 0, state: true))
            #expect(step.edge.destination == 1)

            let both = road.undirected().expanded(initialState: 0) { count, _ in count + 1 }
            let route = try #require(both.shortestPath(from: both.start(at: 0), to: .init(vertex: 0, state: 2), using: .bfs().withinHops(2)))
            #expect(route.vertices.map(\.vertex) == [0, 1, 0])
            #expect(route.edges.map(\.edge.flipped) == [false, true])
        }

        @Test func transitionRunsOnlyForConsumedEdges() throws {
            var calls: [Int] = []
            let graph = InlineGraph(edges: [(0, 1), (0, 2), (0, 3)])
            let view = graph.expanded(initialState: 0) { count, edge in
                calls.append(edge.destination)
                return edge.destination == 1 ? nil : count + 1
            }
            let row = view.outgoingEdges(of: view.start(at: 0))
            var iterator = row.makeIterator()
            #expect(calls.isEmpty)
            let item = iterator.next()
            let first = try #require(item)
            #expect(first.destination.state == 1)
            #expect(calls == [1, 2])
            #expect(view.destination(of: first)?.vertex == 2)
            #expect(calls == [1, 2])
            let second = iterator.next()
            #expect(second?.destination.vertex == 3)
            #expect(calls == [1, 2, 3])
            #expect(row.map(\.destination.vertex) == [2, 3])
        }

        @Test func stateDistinguishesSelfLoopsAndMemoizedRows() {
            let graph = InlineGraph(edges: [(0, 0), (0, 1)])
            let view = graph.expanded(initialState: 0) { count, edge in
                if edge.destination == 1 { return count == 2 ? count : nil }
                return count < 2 ? count + 1 : nil
            }
            let cached = view.memoized()
            let path = cached.shortestPath(from: view.start(at: 0), until: { $0.vertex == 1 }, using: .bfs())
            #expect(path?.vertices.map(\.state) == [0, 1, 2, 2])
            #expect(Set(path?.edges ?? []).count == 3)
        }

        @Test func propertiesFollowTheOriginalDescriptors() throws {
            var graph = AdjacencyList()
            let start = graph.addVertex()
            let end = graph.addVertex { $0[Label.self] = "End" }
            let original = try #require(graph.addEdge(from: start, to: end) { $0[Minutes.self] = 7 })
            let view = graph.expanded(initialState: 2) { state, _ in state - 1 }
            let edge = try #require(view.outgoingEdges(of: view.start(at: start)).first { _ in true })
            #expect(edge.edge == original)
            #expect(view[edge][Minutes.self] == 7)
            #expect(view[edge.destination][Label.self] == "End")
            let cost = view.costFromBase(.property { $0[Minutes.self] })
            #expect(cost.costToExplore(edge, view) == 7)
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func weightedParallelEdgesKeepIdentityAndState() throws {
                let roads = WeightedGraph<Int, UInt> {
                    (0, 1, 4)
                    (0, 1, 1)
                    (1, 2, 2)
                    (0, 2, 7)
                }
                let view = roads.expanded(initialState: 2) { fuel, _ in fuel == 0 ? nil : fuel - 1 }
                let start = view.start(at: 0)
                let outgoing = Array(view.outgoingEdges(of: start))
                #expect(Set(outgoing).count == 3)
                #expect(outgoing[0].destination == outgoing[1].destination)
                let best = try #require(view.shortestPath(from: start, until: { $0.vertex == 2 }, using: .dijkstra(weight: .value)))
                #expect(best.edges.map { roads[$0.edge] } == [1, 2])
                #expect(best.vertices.map(\.state) == [2, 1, 0])
                let goal = StateExpandedGraphView<WeightedGraph<Int, UInt>, Int>.VertexDescriptor(vertex: 2, state: 0)
                #expect(best.destination == goal)
                let astar = view.shortestPath(from: start, to: goal, using: .aStar(weight: view.costFromBase(.value), heuristic: .uniform(UInt.zero)))
                #expect(astar?.edges == best.edges)
            }
        #endif
        @Test func boundedSearchWorksWithoutAVertexList() {
            let line = LazyIncidenceGraph { (vertex: Int) in
                [SimpleEdge(source: vertex, destination: vertex + 1)]
            }
            let view = line.expanded(initialState: false) { odd, _ in !odd }
            let visits = view.search(from: view.start(at: 0), using: .bfs().withinHops(3))
            #expect(visits.map(\.currentVertex.vertex) == [0, 1, 2, 3])
            #expect(visits.map(\.currentVertex.state) == [false, true, false, true])
        }

        @Test func comparesEveryThreeRoomLayoutWithAnExplicitGraph() {
            // Room 1 holds the key. Room 2 is locked. The explicit graph has one
            // vertex for each (room, inventory), numbered room + 3 when carrying a key.
            func roomID(_ room: Int, hasKey: Bool) -> Int { hasKey ? room + 3 : room }
            for mask in 0 ..< 512 {
                var rooms = InlineGraph<Int, SimpleEdge<Int>>()
                var explicit = InlineGraph<Int, SimpleEdge<Int>>()
                for room in 0 ..< 3 {
                    rooms.addVertex(room)
                    explicit.addVertex(room)
                    explicit.addVertex(roomID(room, hasKey: true))
                }
                for from in 0 ..< 3 {
                    for to in 0 ..< 3 where mask & (1 << (3 * from + to)) != 0 {
                        explicit.addEdge(from: roomID(from, hasKey: true), to: roomID(to, hasKey: true))
                        rooms.addEdge(from: from, to: to)
                        if to == 0 { explicit.addEdge(from: from, to: 0) }
                        if to == 1 { explicit.addEdge(from: from, to: roomID(1, hasKey: true)) }
                    }
                }
                let maze = rooms.expanded(initialState: false) { hasKey, edge in
                    guard hasKey || edge.destination != 2 else { return nil }
                    return hasKey || edge.destination == 1
                }
                let distances = maze.search(from: maze.start(at: 0), using: .bfs()).map {
                    (roomID($0.currentVertex.vertex, hasKey: $0.currentVertex.state), Int($0.depth()))
                }
                let expected = explicit.shortestDistances(from: 0, using: .bfs())
                #expect(Dictionary(uniqueKeysWithValues: distances) == expected, "layout \(mask)")
            }
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            @Test func aDiscountChangesTheCheapestRoute() throws {
                let roads = WeightedGraph<String, UInt> {
                    ("Home", "Office", 10)
                    ("Home", "Pass", 1)
                    ("Pass", "Home", 1)
                }
                let view = roads.expanded(initialState: false) { hasPass, edge in
                    hasPass || edge.destination == "Pass"
                }
                let route = try #require(
                    view.shortestPath(
                        from: view.start(at: "Home"),
                        until: { $0.vertex == "Office" },
                        using: .dijkstra(
                            weight: .edge { step -> UInt in
                                if step.source.state && step.destination.vertex == "Office" { return 1 }
                                return roads[step.edge]
                            }
                        )
                    )
                )
                #expect(route.vertices.map(\.vertex) == ["Home", "Pass", "Home", "Office"])
                #expect(route.vertices.map(\.state) == [false, true, true, true])
            }
        #endif

        @Test func cachedRowsRespectBaseCancellation() async {
            await Task {
                let rooms = InlineGraph(edges: [(0, 1)])
                #expect(throws: CancellationError.self) {
                    try rooms.withTaskCancellation { base in
                        let view = base.expanded(initialState: false) { flag, _ in !flag }
                        let cached = view.memoized()
                        let start = view.start(at: 0)
                        #expect(Array(cached.outgoingEdges(of: start)).count == 1)
                        withUnsafeCurrentTask { $0?.cancel() }
                        #expect(Array(cached.outgoingEdges(of: start)).isEmpty)
                    }
                }
            }.value
        }
    }
#endif
