#if !GRAPHS_USES_TRAITS || GRAPHS_PLANARITY
    import Graphs
    import Testing

    struct EdgeListPlanarityTests {
        typealias Input = SinglePassPlanarityTests.Input

        struct Links: IncidenceGraph, EdgeListGraph {
            typealias VertexDescriptor = Int
            typealias EdgeDescriptor = Int
            let input: Input

            init(_ arcs: [(Int, Int)]) {
                input = Input(0, arcs)
            }

            func edges() -> [Int] { input.edges() }
            func outgoingEdges(of vertex: Int) -> [Int] { input.outgoingEdges(of: vertex) }
            func source(of edge: Int) -> Int? { input.source(of: edge) }
            func destination(of edge: Int) -> Int? { input.destination(of: edge) }
        }

        @Test func onlyDistinctNonLoopEdgesDeterminePlanarity() {
            let utilities = SinglePassPlanarityTests.bipartite
            let repeated = utilities + utilities.map { ($0.1, $0.0) } + [(99, 99)]
            #expect(!Links(repeated).isPlanar())
            #expect(!Links(repeated).isPlanar(using: .leftRight()))
            #expect(!Links(repeated).isPlanar(using: .eulerFormula()))
            let fewer = Links(repeated.filter { Set([$0.0, $0.1]) != [0, 3] })
            #expect(fewer.isPlanar())
            #expect(fewer.input.edgeReads == 1 && fewer.input.vertexReads == 0)
            #expect(fewer.input.destinations == Array(fewer.input.arcs.indices))
            #expect(Links([]).isPlanar())
        }

        @Test func densePrefixProvesNonplanarityButAnObserverGetsFinalCounts() {
            let complete = SinglePassPlanarityTests.complete
            let prefix = complete.filter { $0.1 < 5 }
            let arcs = prefix + complete.filter { $0.1 == 5 } + [(1, 0), (6, 6)]
            let graph = Links(arcs)
            #expect(!graph.isPlanar())
            #expect(graph.input.destinations == Array(prefix.indices))

            typealias Euler = EulerFormulaPlanarProperty<Links>
            var counts: [Int] = []
            let observed = Euler().observing(Euler.EventCases.eulerBoundViolated) { counts = [$0.vertices, $0.edges, $0.maximumEdges] }
            let full = Links(arcs)
            #expect(!full.isPlanar(using: observed))
            #expect(full.input.destinations == Array(arcs.indices))
            #expect(counts == [6, 15, 12])
        }

        @Test func genericCallPreservesTheVertexListShortcut() {
            func check<G: IncidenceGraph & EdgeListGraph>(_ graph: G) -> Bool where G.VertexDescriptor: Hashable {
                graph.isPlanar()
            }
            let small = Input(4, [(0, 1)])
            #expect(check(small))
            #expect(small.vertexReads == 1 && small.edgeReads == 0)
        }

        @Test func cancelledSourceStopsBeforeTheDestinationAndResultEvent() async {
            await Task {
                let links = Links(SinglePassPlanarityTests.bipartite)
                links.input.onSource = { withUnsafeCurrentTask { $0?.cancel() } }
                var events = 0
                let result = try? links.withTaskCancellation { graph in
                    graph.isPlanar(using: .leftRight().observing { _ in events += 1 })
                }
                #expect(result == nil)
                #expect(events == 1)
                #expect(links.input.sources == [0] && links.input.destinations.isEmpty)
            }.value
        }
    }
#endif
