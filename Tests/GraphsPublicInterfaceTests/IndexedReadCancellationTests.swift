import Graphs
import Testing

struct IndexedReadCancellationTests {
    enum Stop: CaseIterable, Sendable {
        case before, hash, comparison
    }

    private final class Vertex: Hashable {
        var stop: Stop?

        func hash(into hasher: inout Hasher) {
            if stop == .hash { withUnsafeCurrentTask { $0?.cancel() } }
            hasher.combine(ObjectIdentifier(self))
        }

        static func == (lhs: Vertex, rhs: Vertex) -> Bool {
            if lhs.stop == .comparison { withUnsafeCurrentTask { $0?.cancel() } }
            return lhs === rhs
        }
    }

    @MainActor
    private func check(
        _ reads: [(String, () -> Int)],
        vertices: [Vertex],
        stop: Stop,
        checked: Bool
    ) async {
        for (name, read) in reads {
            let count = read()
            #expect(count > 0)
            await Task { @MainActor in
                for vertex in vertices { vertex.stop = stop }
                if stop == .before { withUnsafeCurrentTask { $0?.cancel() } }
                let actual = read()
                for vertex in vertices { vertex.stop = nil }
                #expect(Task.isCancelled, "\(name)")
                #expect(actual == (checked ? 0 : count), "\(name), checked = \(checked)")
            }.value
            #expect(read() == count)
        }
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func boundDistances(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = WeightedGraph<Vertex, Int> { (a, b, 1) }
        let row = graph.shortestPaths(from: a, using: .bfs())
        let checked = try graph.withTaskCancellation { $0.shortestPaths(from: a) }
        let plain = row.unbound
        let ties = try graph.withTaskCancellation { $0.shortestPaths(from: a, using: .bfs().recordingAllPredecessors()) }
        let distances = checked.distanceMap
        let predecessors = checked.predecessorMap
        await check(
            [
                ("bound distance", { checked.distance(to: b)?.finiteValue ?? 0 }),
                ("bound tied distance map", { ties.distanceMap[b]?.finiteValue ?? 0 }),
                ("bound tied predecessor map", { ties.predecessorMap[b]?.count ?? 0 }),
                ("bound distance map", { distances[b]?.finiteValue ?? 0 }),
                ("bound predecessor map", { predecessors[b] == nil ? 0 : 1 }),
            ],
            vertices: [a, b],
            stop: stop,
            checked: true
        )
        await check(
            [
                ("plain distance map", { plain.distanceMap[b]?.finiteValue ?? 0 }),
                ("plain predecessor map", { plain.predecessorMap[b] == nil ? 0 : 1 }),
                ("plain distance", { plain.distance(to: b)?.finiteValue ?? 0 }),
                ("saved distance", { row.distance(to: b)?.finiteValue ?? 0 }),
            ],
            vertices: [a, b],
            stop: stop,
            checked: false
        )
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func boundTables(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = InlineGraph(edges: [(a, b)])
        let table = try graph.withTaskCancellation { $0.shortestPathsForAllPairs(repeating: .bfs()) }
        await check(
            [
                ("pair cost", { table.distance(from: a, to: b)?.finiteValue ?? 0 }),
                ("pair reachability", { table.hasPath(from: a, to: b) ? 1 : 0 }),
                ("pair path", { table.path(from: a, to: b)?.edges.count ?? 0 }),
                ("source row", { table.shortestPaths(from: a) == nil ? 0 : 1 }),
                ("eccentricities", { table.eccentricities().values.count }),
            ],
            vertices: [a, b],
            stop: stop,
            checked: true
        )
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func boundReachability(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = InlineGraph(edges: [(a, b)])
        let row = graph.shortestPaths(from: a)
        let checked = try graph.withTaskCancellation { $0.shortestPaths(from: a) }
        let plain = row.unbound
        await check(
            [("bound reachability", { checked.hasPath(to: b) ? 1 : 0 })],
            vertices: [a, b],
            stop: stop,
            checked: true
        )
        await check(
            [("plain reachability", { plain.hasPath(to: b) ? 1 : 0 })],
            vertices: [a, b],
            stop: stop,
            checked: false
        )
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func inducedMembership(stop: Stop) async throws {
        let vertices = (0 ..< 40).map { _ in Vertex() }
        let first = vertices[0]
        let graph = LazyIncidenceGraph { (_: Vertex) in [first] }

        func verify<G: IncidenceGraph>(_ base: G, checked: Bool) async where G.VertexDescriptor == Vertex, G.EdgeDescriptor == SimpleEdge<Vertex> {
            let selected = base.induced(by: vertices)
            func member(_ graph: some VertexListGraph<Vertex, G.EdgeDescriptor>) -> Int {
                graph.contains(vertex: first) ? 1 : 0
            }
            let loop = SimpleEdge(source: first, destination: first)
            var reads: [(String, () -> Int)] = [
                ("source", { selected.source(of: loop) == nil ? 0 : 1 }),
                ("destination", { selected.destination(of: loop) == nil ? 0 : 1 }),
                ("indexed membership", { selected.contains(vertex: first) ? 1 : 0 }),
            ]
            if stop != .hash {
                reads.append(("generic membership", { member(selected) }))
            }
            if stop == .before {
                reads.append(("count", { selected.vertexCount }))
                reads.append(("listing", { selected.vertices().count }))
            }
            await check(reads, vertices: vertices, stop: stop, checked: checked)
        }
        let checked = try graph.withTaskCancellation { $0 }
        await verify(checked, checked: true)
        await verify(graph, checked: false)
    }

    @MainActor
    @Test func interruptedMembershipDoesNotYieldACrossing() async throws {
        let inside = Vertex()
        let outside = Vertex()
        let graph = LazyIncidenceGraph { (_: Vertex) in [outside] }
        let selected = try graph.withTaskCancellation { $0.induced(by: [inside]) }
        await check(
            [("outgoing cut", { Array(selected.edgesLeaving()).count })],
            vertices: [inside, outside],
            stop: .comparison,
            checked: true
        )
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func incomingIndexAndReversal(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = WeightedGraph<Vertex, Int> { (a, b, 1) }

        func verify<G: BidirectionalGraph>(_ index: G, checked: Bool) async where G.VertexDescriptor == Vertex {
            await check(
                [
                    ("incoming", { Array(index.incomingEdges(of: b)).count }),
                    ("in-degree", { index.inDegree(of: b) }),
                    ("reversed outgoing", { Array(index.reversed().outgoingEdges(of: b)).count }),
                    ("reversed out-degree", { index.reversed().outDegree(of: b) }),
                ],
                vertices: [a, b],
                stop: stop,
                checked: checked
            )
        }
        let checked = try graph.withTaskCancellation { $0.indexingIncomingEdges() }
        await verify(checked, checked: true)
        await verify(graph.indexingIncomingEdges(), checked: false)
    }
}

extension IndexedReadCancellationTests {
    @MainActor
    private func verify<G: BidirectionalGraph & EdgeLookupGraph & VertexListGraph & EdgeListGraph>(
        _ index: G,
        from a: Vertex,
        to b: Vertex,
        stop: Stop,
        checked: Bool
    ) async where G.VertexDescriptor == Vertex {
        var reads: [(String, () -> Int)] = [
            ("outgoing", { Array(index.outgoingEdges(of: a)).count }),
            ("incoming", { Array(index.incomingEdges(of: b)).count }),
            ("out-degree", { index.outDegree(of: a) }),
            ("in-degree", { index.inDegree(of: b) }),
            ("lookup", { index.edge(from: a, to: b) == nil ? 0 : 1 }),
        ]
        if stop == .before {
            reads.append(("vertices", { Array(index.vertices()).count }))
            reads.append(("edges", { Array(index.edges()).count }))
            reads.append(("vertex count", { index.vertexCount }))
            reads.append(("edge count", { index.edgeCount }))
        }
        await check(reads, vertices: [a, b], stop: stop, checked: checked)
    }

    @MainActor
    @Test(arguments: Stop.allCases)
    func treeAndForestIndexes(stop: Stop) async throws {
        let a = Vertex()
        let b = Vertex()
        let graph = WeightedGraph<Vertex, Int> { (a, b, 1) }.undirected()
        let checked = try graph.withTaskCancellation { $0 }

        await verify(try #require(checked.rooted(at: a)), from: a, to: b, stop: stop, checked: true)
        await verify(try #require(checked.rootedForest()), from: a, to: b, stop: stop, checked: true)
        await verify(try #require(checked.tree()), from: b, to: a, stop: stop, checked: true)
        await verify(try #require(checked.forest()), from: b, to: a, stop: stop, checked: true)
        await verify(try #require(graph.rooted(at: a)), from: a, to: b, stop: stop, checked: false)
        await verify(try #require(graph.rootedForest()), from: a, to: b, stop: stop, checked: false)
        await verify(try #require(graph.tree()), from: b, to: a, stop: stop, checked: false)
        await verify(try #require(graph.forest()), from: b, to: a, stop: stop, checked: false)
    }
}

extension IndexedReadCancellationTests {
    @MainActor
    @Test func aForestListingStopsWithinTheCurrentComponent() async throws {
        let graph = WeightedGraph<Int, Int> {
            (0, 1, 1)
            (1, 2, 1)
        }.undirected()
        let forest = try #require(try graph.withTaskCancellation { $0.forest() })
        let plain = try #require(graph.forest())
        let rooted = try #require(try graph.withTaskCancellation { $0.rootedForest() })
        await Task { @MainActor in
            var roots = rooted.roots().makeIterator()
            var checked = forest.edges().makeIterator()
            var ordinary = plain.edges().makeIterator()
            #expect(checked.next() != nil)
            #expect(ordinary.next() != nil)
            withUnsafeCurrentTask { $0?.cancel() }
            #expect(checked.next() == nil)
            #expect(roots.next() == nil)
            #expect(ordinary.next() != nil)
        }.value
        #expect(Array(forest.edges()).count == 2)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension IndexedReadCancellationTests {
        @MainActor
        @Test(arguments: Stop.allCases)
        func spanningResults(stop: Stop) async throws {
            let a = Vertex()
            let b = Vertex()
            // Small ordered dictionaries can use comparisons alone. Exercise
            // both hashing and equality with a larger spanning result.
            let vertices = [a, b] + (0 ..< 40).map { _ in Vertex() }
            let graph = WeightedGraph<Vertex, Int> {
                for (u, v) in zip(vertices, vertices.dropFirst()) { (u, v, 1) }
            }.undirected()
            let checked = try graph.withTaskCancellation { $0 }
            let tree = try #require(checked.minimumSpanningTree(weight: .value))
            let forest = checked.minimumSpanningForest(weight: .value)
            await check(
                [
                    ("tree membership", { tree.contains(vertex: a) ? 1 : 0 }),
                    ("forest membership", { forest.contains(vertex: b) ? 1 : 0 }),
                ],
                vertices: [a, b],
                stop: stop,
                checked: true
            )
            await verify(tree, from: a, to: b, stop: stop, checked: true)
            await verify(forest, from: b, to: a, stop: stop, checked: true)
            let plain = try #require(graph.minimumSpanningTree(weight: .value))
            await verify(plain, from: a, to: b, stop: stop, checked: false)
            await verify(graph.minimumSpanningForest(weight: .value), from: b, to: a, stop: stop, checked: false)
        }
    }
#endif
