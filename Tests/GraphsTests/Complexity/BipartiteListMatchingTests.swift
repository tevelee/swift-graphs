#if !GRAPHS_USES_TRAITS || (GRAPHS_OPTIMIZATION && GRAPHS_BIPARTITE_GRAPH)
    @testable import Graphs
    import Testing

    struct BipartiteListMatchingTests {
        private struct SplitMix64: RandomNumberGenerator {
            var state: UInt64

            mutating func next() -> UInt64 {
                state &+= 0x9E37_79B9_7F4A_7C15
                var z = state
                z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
                z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
                return z ^ (z >> 31)
            }
        }

        private final class Counter { var comparisons = 0 }

        private struct CountedVertex: Hashable {
            let id: Int
            let counter: Counter

            static func == (lhs: Self, rhs: Self) -> Bool {
                lhs.counter.comparisons += 1
                return lhs.id == rhs.id
            }

            func hash(into hasher: inout Hasher) { hasher.combine(id) }
        }

        private struct CountedVertices: VertexStorage {
            var listed: [CountedVertex] = []
            var members: Set<CountedVertex> = []
            let counter: Counter
            var vertexCount: Int { listed.count }

            func vertices() -> [CountedVertex] { listed }
            func contains(_ vertex: CountedVertex) -> Bool { members.contains(vertex) }

            mutating func addVertex() -> CountedVertex {
                let vertex = CountedVertex(id: listed.count, counter: counter)
                listed.append(vertex)
                members.insert(vertex)
                return vertex
            }

            mutating func remove(vertex: CountedVertex) {
                listed.removeAll { $0 == vertex }
                members.remove(vertex)
            }
        }

        @Test func aListWithoutRowsIsReadOnce() throws {
            try checkComparisons(.ordered())
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                try checkComparisons(.coo())
            #endif
        }

        // Scanning the edge list for each of the 2n rows compares 2n * n sources.
        private func checkComparisons<Store: ScannedEdgeStorage>(_ store: Store) throws where Store.Vertex == CountedVertex {
            typealias Market = StorageBackedBipartiteAdjacencyList<
                CountedVertices,
                Store,
                DictionaryPropertyMap<CountedVertex, VertexPropertyValues>,
                DictionaryPropertyMap<Store.Edge, EdgePropertyValues>
            >
            let size = 400
            let counter = Counter()
            var market = Market(
                vertexStorage: CountedVertices(counter: counter),
                edgeStorage: store,
                vertexPropertyStorage: .init(defaultValue: .init()),
                edgePropertyStorage: .init(defaultValue: .init())
            )
            let workers = (0 ..< size).map { _ in market.addVertex(to: .left) }
            let jobs = (0 ..< size).map { _ in market.addVertex(to: .right) }
            for (worker, job) in zip(workers, jobs) { market.addEdge(from: worker, to: job) }

            func check(_ algorithm: some MatchingAlgorithm<Market>) throws {
                counter.comparisons = 0
                let matching = market.maximumMatching(using: algorithm)
                #expect(matching.matchingSize == size)
                #expect(counter.comparisons < 100 * size)

                counter.comparisons = 0
                let cover = try matching.verify(in: market)
                #expect(cover.count == size)
                #expect(counter.comparisons < 100 * size)
            }
            try check(.hopcroftKarp())
            try check(.hungarian(minimizing: .uniform(1)))
        }

        /// Edges point both ways and can be parallel. Removals leave gaps, which some stores fill again.
        private func groupedRowsMatch<Store: ScannedEdgeStorage>(_ store: Store, seed: UInt64) -> Bool
        where Store.Vertex == OrderedVertexStorage.Vertex {
            var random = SplitMix64(state: seed)
            var list = BipartiteAdjacencyList.with(edges: store)
            let vertices = (0 ..< 24).map { list.addVertex(to: $0.isMultiple(of: 2) ? .left : .right) }
            var edges: [Store.Edge] = []
            for _ in 0 ..< 60 {
                let source = Int.random(in: 0 ..< 24, using: &random)
                let destination = Int.random(in: 0 ..< 24, using: &random)
                if let edge = list.addEdge(from: vertices[source], to: vertices[destination]) { edges.append(edge) }
                if Int.random(in: 0 ..< 5, using: &random) == 0, !edges.isEmpty {
                    list.remove(edge: edges.remove(at: Int.random(in: edges.indices, using: &random)))
                }
            }
            let rows = list.groupedOutgoingEdges()
            return vertices.allSatisfy { rows[$0, default: []] == Array(list.outgoingEdges(of: $0)) }
        }

        @Test func structuralChecksScanStoredEndpointsOnce() throws {
            try checkStructuralWork(.ordered())
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                try checkStructuralWork(.coo())
            #endif
        }

        private func checkStructuralWork<Store: ScannedEdgeStorage>(_ store: Store) throws where Store.Vertex == CountedVertex {
            let count = 401
            let counter = Counter()
            var graph = AdjacencyList.with(vertices: CountedVertices(counter: counter), edges: store)
            let vertices = (0 ..< count).map { _ in graph.addVertex() }
            for (a, b) in zip(vertices, vertices.dropFirst()) { graph.addEdge(from: a, to: b) }

            // Rebuilding each row from this chain would compare count * (count - 1) sources.
            let order = TopologicalSortResult(sortedVertices: vertices)
            counter.comparisons = 0
            try order.verify(in: graph)
            #expect(counter.comparisons < 50 * count)
            #expect(graph.respectsTopologicalOrder(vertices, expectedIncidences: count - 1))
            #expect(!graph.respectsTopologicalOrder(vertices, expectedIncidences: count))

            counter.comparisons = 0
            try graph.verify(bipartition: (left: vertices.filter { $0.id.isMultiple(of: 2) }, right: vertices.filter { !$0.id.isMultiple(of: 2) }))
            #expect(counter.comparisons < 50 * count)

            let colors = Dictionary(uniqueKeysWithValues: vertices.map { ($0, $0.id % 3) })
            let coloring = GraphColoring(vertexColors: colors, isProper: true)
            counter.comparisons = 0
            try coloring.verify(in: graph)
            #expect(counter.comparisons < 50 * count)

            graph.addEdge(from: vertices[count - 1], to: vertices[0])
            let cycle = TopologicalSortResult(sortedVertices: [], hasCycle: true, cycleVertices: vertices)
            counter.comparisons = 0
            try cycle.verify(in: graph)
            #expect(counter.comparisons < 50 * count)

            counter.comparisons = 0
            try graph.verify(oddCycle: vertices)
            #expect(counter.comparisons < 50 * count)
        }

        @Test(arguments: 0 ..< 20 as Range<UInt64>)
        func groupedRowsKeepTheOrderOfEachRow(seed: UInt64) {
            #expect(groupedRowsMatch(.ordered(), seed: seed))
            #if !GRAPHS_USES_TRAITS || GRAPHS_SPECIALIZED_STORAGE
                #expect(groupedRowsMatch(.coo(), seed: seed))
            #endif
        }
    }
#endif
