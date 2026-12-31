#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct SinglePassPlanarityTests {
        final class Input: IncidenceGraph, VertexListGraph, EdgeListGraph {
            var listing: [Int]
            let arcs: [(Int, Int)]
            let storedCounts: Bool
            var vertexReads = 0
            var edgeReads = 0
            var onSource: (() -> Void)?
            var sources: [Int] = []
            var destinations: [Int] = []

            init(_ count: Int, _ arcs: [(Int, Int)], storedCounts: Bool = false) {
                listing = Array((0 ..< count).reversed())
                self.arcs = arcs
                self.storedCounts = storedCounts
            }

            var vertexCount: Int { storedCounts ? listing.count : vertices().count }
            var edgeCount: Int { storedCounts ? arcs.count : edges().count }

            func vertices() -> [Int] {
                vertexReads += 1
                return vertexReads == 1 ? listing : []
            }

            func edges() -> [Int] {
                edgeReads += 1
                return edgeReads == 1 ? Array(arcs.indices) : []
            }

            func outgoingEdges(of vertex: Int) -> [Int] {
                Issue.record("The edge list supplies the entire projection")
                return []
            }

            func source(of edge: Int) -> Int? {
                sources.append(edge)
                onSource?()
                return arcs[edge].0
            }

            func destination(of edge: Int) -> Int? {
                destinations.append(edge)
                return arcs[edge].1
            }
        }

        static let bipartite = (0 ..< 3).flatMap { a in (3 ..< 6).map { b in (a, b) } }
        static let complete = (0 ..< 6).flatMap { a in ((a + 1) ..< 6).map { b in (a, b) } }

        @Test(arguments: [false, true])
        func aSparseObstructionNeedsTheExactTest(storedCounts: Bool) {
            let input = Input(6, Self.bipartite, storedCounts: storedCounts)
            #expect(!input.isPlanar())
            #expect(input.vertexReads == 1)
            #expect(input.edgeReads == 1)
            #expect(input.destinations == Array(0 ..< 9))
            #expect(Input(6, Self.bipartite, storedCounts: storedCounts).satisfiesPlanarEdgeBound())
            var events: [String] = []
            let observed = LeftRightPlanarProperty<Input>().observing { event in
                switch event {
                    case .embeddingStarted: events.append("start")
                    case .embeddingSucceeded: events.append("planar")
                    case .embeddingFailed: events.append("nonplanar")
                }
            }
            #expect(!Input(6, Self.bipartite, storedCounts: storedCounts).isPlanar(using: observed))
            #expect(events == ["start", "nonplanar"])
            #expect(!Input(6, Self.bipartite, storedCounts: storedCounts).isPlanar(using: .eulerFormula()))
        }

        @Test func onlyAnObservedViolationNeedsTheFullDistinctEdgeCount() {
            let arcs = [(0, 0), (1, 0), (0, 1)] + Self.complete
            let bound = Input(6, arcs)
            #expect(!bound.satisfiesPlanarEdgeBound())
            #expect(bound.destinations == Array(0 ..< 16))
            let exact = Input(6, arcs)
            #expect(!exact.isPlanar(using: .eulerFormula()))
            #expect(exact.destinations == bound.destinations)
            let observed = Input(6, arcs)
            var counts: [Int] = []
            typealias Euler = EulerFormulaPlanarProperty<Input>
            let strategy = Euler().observing(Euler.EventCases.eulerBoundViolated) { counts = [$0.vertices, $0.edges, $0.maximumEdges] }
            #expect(!observed.isPlanar(using: strategy))
            #expect(counts == [6, 15, 12])
            #expect(observed.destinations == Array(arcs.indices))
        }

        @Test func repeatedVerticesDoNotRaiseTheEulerBound() {
            func completeFive() -> Input {
                let input = Input(5, Self.complete.filter { $0.1 < 5 })
                input.listing.append(0)
                return input
            }

            let graph = completeFive()
            #expect(!graph.satisfiesPlanarEdgeBound())
            #expect(graph.vertexReads == 1 && graph.edgeReads == 1)
            typealias Euler = EulerFormulaPlanarProperty<Input>
            var counts: [Int] = []
            let observed = Euler().observing(Euler.EventCases.eulerBoundViolated) { counts = [$0.vertices, $0.edges, $0.maximumEdges] }
            #expect(!completeFive().isPlanar(using: observed))
            #expect(counts == [5, 10, 9])
        }

        @Test func drawingUsesOneGridPositionPerDistinctVertex() throws {
            let input = Input(5, [(0, 1), (0, 2), (1, 2)])
            input.listing.append(4)
            let drawing = try #require(input.planarDrawing())
            #expect(drawing.positions.count == 5)
            #expect(drawing.width <= 6)
            #expect(drawing.height <= 3)
            #expect(input.vertexReads == 1 && input.edgeReads == 1)
        }

        @Test func aGenericRowClientStillUsesTheListedShortcut() {
            func fits<G: IncidenceGraph & VertexListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
                graph.satisfiesPlanarEdgeBound()
            }
            let sparse = Input(6, Self.bipartite)
            #expect(fits(sparse))
            #expect(sparse.vertexReads == 1 && sparse.edgeReads == 1)
            #expect(sparse.sources.isEmpty && sparse.destinations.isEmpty)

            let dense = Input(6, Self.complete, storedCounts: true)
            let check = dense.satisfiesPlanarEdgeBound
            #expect(!check(true))
            #expect(dense.vertexReads == 0 && dense.edgeReads == 0)
            #expect(!check(false))
            #expect(dense.vertexReads == 1 && dense.edgeReads == 1)
        }

        @Test func cheapDecisionsDoNotResolveEndpoints() {
            let simple = Input(6, Self.complete, storedCounts: true)
            #expect(!simple.satisfiesPlanarEdgeBound(assumingSimpleGraph: true))
            #expect(simple.vertexReads == 0 && simple.edgeReads == 0)
            let small = Input(4, [(0, 1)])
            var events = 0
            #expect(small.isPlanar(using: .leftRight().observing { _ in events += 1 }))
            #expect(events == 0 && small.edgeReads == 0)
            let sparse = Input(6, Array(Self.bipartite.dropLast()))
            #expect(sparse.isPlanar())
            #expect(sparse.sources.isEmpty)
        }

        struct Stream: IncidenceGraph, VertexListGraph, EdgeListGraph {
            let input: Input
            var vertexCount: Int { input.vertexCount }
            var edgeCount: Int { input.edgeCount }
            func vertices() -> AnyIterator<Int> { AnyIterator(input.vertices().makeIterator()) }
            func edges() -> AnyIterator<Int> { AnyIterator(input.edges().makeIterator()) }
            func outgoingEdges(of vertex: Int) -> [Int] { input.outgoingEdges(of: vertex) }
            func source(of edge: Int) -> Int? { input.source(of: edge) }
            func destination(of edge: Int) -> Int? { input.destination(of: edge) }
        }

        @Test func embeddingAndDrawingStopAtTheFirstDistinctEdgeAboveTheBound() throws {
            let arcs = [(0, 0), (1, 0), (0, 1)] + Self.complete
            let input = Input(6, arcs)
            var reported: [[Int]] = []
            let strategy = LeftRightPlanarEmbedding<Stream>().observing { event in
                if case .nonPlanarFound(let certificate) = event { reported = certificate.edges }
            }
            let result = Stream(input: input).planarEmbedding(using: strategy)
            let certificate = try #require(result.kuratowskiSubgraph)
            #expect(certificate.edges == reported)
            #expect(input.vertexReads == 1 && input.edgeReads == 1)
            #expect(input.sources == Array(0 ..< 16))
            #expect(input.destinations == input.sources)
            let prefix = Set(arcs.prefix(16).map { Set([$0.0, $0.1]) })
            #expect(certificate.edges.allSatisfy { prefix.contains(Set($0)) })

            let drawing = Input(6, arcs)
            #expect(Stream(input: drawing).planarDrawing() == nil)
            #expect(drawing.sources == input.sources && drawing.destinations == input.destinations)
        }

        @Test func triangulatedOctahedronAtTheBoundStillReadsTheFinalArc() throws {
            let arcs = Self.complete.filter { $0.0 / 2 != $0.1 / 2 } + [(1, 1)]
            let input = Input(6, arcs)
            let embedding = try #require(input.planarEmbedding().embedding)
            #expect(embedding.edgeCount == 12 && embedding.eulerCharacteristic == 2)
            #expect(input.destinations == Array(arcs.indices))
        }

        @Test func certificateDropsPendantTreesAndDisconnectedPaths() throws {
            let tail = (5 ..< 40).map { ($0, $0 + 1) }
            let input = Input(45, Self.bipartite + tail + [(41, 42), (42, 43), (42, 44)])
            let certificate = try #require(input.planarEmbedding().kuratowskiSubgraph)
            #expect(certificate.kind == .k33)
            #expect(Set(certificate.branchVertices) == Set(0 ..< 6))
            #expect(certificate.edgeCount == 9)
            #expect(Set(certificate.edges.map { Set($0) }) == Set(Self.bipartite.map { Set([$0.0, $0.1]) }))
        }

        @Test func aCursorDoesNotNeedASecondPassForCounts() {
            let input = Input(6, Self.complete)
            #expect(!Stream(input: input).isPlanar())
            #expect(input.vertexReads == 1 && input.edgeReads == 1)
            #expect(input.destinations == Array(0 ..< 13))
            let parallel = Input(6, Array(repeating: (0, 1), count: 15))
            #expect(Stream(input: parallel).satisfiesPlanarEdgeBound())
            #expect(parallel.vertexReads == 1 && parallel.edgeReads == 1)
            #expect(parallel.destinations == Array(parallel.arcs.indices))
        }
    }
#endif
