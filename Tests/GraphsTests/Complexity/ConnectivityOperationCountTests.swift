import Graphs
import Testing

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    struct ConnectivityOperationCountTests {
        private final class Stop: Hashable {
            var hashes = 0

            static func == (lhs: Stop, rhs: Stop) -> Bool { lhs === rhs }
            func hash(into hasher: inout Hasher) {
                hashes += 1
                hasher.combine(ObjectIdentifier(self))
            }
        }

        private struct ParallelRows: IncidenceGraph, VertexListGraph {
            let start = Stop()
            let end = Stop()
            let copies: Int
            let interrupt: Bool

            var vertexCount: Int { 2 }
            func vertices() -> [Stop] { [start, end] }
            func outDegree(of vertex: Stop) -> Int { vertex === start ? copies : 0 }
            func outgoingEdges(of vertex: Stop) -> Range<Int> {
                if vertex === start {
                    start.hashes = 0
                    end.hashes = 0
                }
                return 0 ..< outDegree(of: vertex)
            }

            func source(of edge: Int) -> Stop? { start }
            func destination(of edge: Int) -> Stop? {
                if interrupt { withUnsafeCurrentTask { $0?.cancel() } }
                return end
            }
        }

        @Test func unionFindReusesTheRegisteredSourceIndex() {
            let graph = ParallelRows(copies: 4096, interrupt: false)
            let result = graph.connectedComponents(using: .unionFind())
            // Allow constant work to index the finished result.
            #expect(graph.start.hashes <= 4)
            #expect(result.components == [[graph.start, graph.end]])
        }

        @Test func unionFindDoesNotHashAnInterruptedEndpoint() async {
            await Task {
                let graph = ParallelRows(copies: 1, interrupt: true)
                #expect(throws: CancellationError.self) {
                    try graph.withTaskCancellation { view in
                        let result = view.connectedComponents(using: .unionFind())
                        #expect(result.components.isEmpty)
                    }
                }
                #expect(graph.start.hashes == 0)
                #expect(graph.end.hashes == 0)
            }.value
        }

        // Two vertices need only two incoming rows, regardless of parallel edge count.
        @Test(arguments: [1, 1024, 4096])
        func dominatorRefinementHashesVerticesIndependentlyOfMultiplicity(copies: Int) throws {
            let start = Stop()
            let end = Stop()
            let graph = LazyIncidenceGraph { (vertex: Stop) in
                Array(repeating: vertex === start ? end : start, count: copies)
            }
            var afterDFS: Int?
            let tree = try #require(
                graph.dominatorTree(
                    from: start,
                    using: .iterative().observing { event in
                        if case .vertexFinished(let vertex) = event, vertex === start {
                            afterDFS = start.hashes + end.hashes
                        }
                    }
                )
            )
            let baseline = try #require(afterDFS)
            // Allow indexing and hashing both vertices in the output tree.
            #expect(start.hashes + end.hashes - baseline <= 128)
            #expect(tree.parent(of: end) === start)
        }

        // Regression budget. DisjointSets already records the listed vertices.
        // On an isolate the only predicate calls needed are listing and row access.
        @Test(arguments: [1, 2, 64])
        func unionFindReusesRegisteredVertices(size: Int) {
            let graph = CountedGraph(vertices: size, arcs: [])
            var checks = 0
            let filtered = graph.filterVertices { _ in
                checks += 1
                return true
            }
            let components = filtered.connectedComponents(using: .unionFind()).components
            #expect(components == (0 ..< size).map { [$0] })
            #expect(graph.listings.count == 1)
            #expect(checks <= 2 * size)
        }

        // A filtered undirected graph can scan every pair to answer the symmetry
        // query. Each orientation can be checked once for symmetry, once
        // while listing the row and once when resolving its destination.
        @Test(arguments: [2, 64], [false, true])
        func weakTraversalsCheckSymmetryOnce(size: Int, split: Bool) {
            var graph = WeightedGraph<Int, Int>()
            for vertex in 0 ... size { graph.addVertex(vertex) }
            for vertex in 1 ... size { graph.addEdge(from: 0, to: vertex, value: vertex) }
            let last = Array(graph.edges()).last
            var checks = 0
            let view = graph.undirected().filterEdges { edge in
                checks += 1
                return !split || edge.base != last || edge.flipped
            }
            #expect(view.connectedComponents().componentCount == 1)
            #expect(checks <= 6 * size)
            checks = 0
            #expect(view.isBipartite(using: .dfs()))
            #expect(checks <= 6 * size)
            checks = 0
            #expect(view.articulationPoints().cutVertices == [0])
            #expect(checks <= 6 * size)
        }

        // Kosaraju needs one pass in each direction. Tarjan needs only the forward pass.
        @Test(arguments: GraphFamily.allCases, [1, 16])
        func strongComponentsUseLinearPasses(_ family: GraphFamily, size: Int) {
            let graph = family.make(size: size).graph
            let expected = family == .dense ? 1 : graph.adjacency.count
            let components = graph.stronglyConnectedComponents(using: .kosaraju()).components
            #expect(components.count == expected)
            #expect(graph.listings.count == 1)
            #expect(graph.rows.sorted() == Array(graph.adjacency.indices))
            #expect(graph.incomingRows.sorted() == graph.rows.sorted())
            #expect(graph.destinations.sorted() == Array(graph.arcs.indices))
            #expect(graph.sources.sorted() == Array(graph.arcs.indices))
            let rows = graph.sequences + graph.incomingSequences
            let singlePass = rows.allSatisfy(\.consumedOnce)
            #expect(singlePass)

            let other = family.make(size: size).graph
            let streamed = other.lazy.stronglyConnectedComponents()
            #expect(other.listings.isEmpty)
            #expect(Set(streamed.map { Set($0) }) == Set(components.map { Set($0) }))
            #expect(other.listings.count == 1 && other.incomingRows.isEmpty)
            #expect(other.rows.sorted() == graph.rows.sorted())
            #expect(other.edgePulls == graph.arcs.count)
        }

        @Test func tarjanStopsWhenFirstComponentCloses() {
            let graph = GraphFamily.disconnected.make(size: 128).graph
            let iterator = graph.lazy.stronglyConnectedComponents().makeIterator()
            #expect(iterator.next() == [1])
            #expect(graph.listings.first?.pulls == 1)
            #expect(graph.rows == [0, 1])
            #expect(iterator.next() == [0])
            #expect(graph.rows == [0, 1])
        }

        // Count dependencies once. Only the requested batches release their successors.
        @Test(arguments: [1, 8, 32])
        func readyGenerationsResumeAtBatchBoundaries(layers: Int) {
            let graph = GraphFamily.diamonds.make(size: layers).graph
            var examined = 0
            let batches = graph.lazy.topologicalGenerations().observing { event in
                if case .edgeExamined = event { examined += 1 }
            }.makeIterator()
            #expect(batches.next() == [0])
            #expect(graph.edgePulls == 4 * layers)
            #expect(examined == 4 * layers + 2)
            #expect(batches.next() == [1, 2])
            #expect(graph.edgePulls == 4 * layers)
            #expect(examined == 4 * layers + 4)
            while batches.next() != nil {}
            #expect(graph.edgePulls == 4 * layers)
            #expect(examined == 8 * layers)
            #expect(graph.rows.sorted() == Array(graph.adjacency.indices))
            #expect(graph.destinations.sorted() == Array(graph.arcs.indices))
            #expect(graph.listings.count == 1)
        }
    }
#endif
