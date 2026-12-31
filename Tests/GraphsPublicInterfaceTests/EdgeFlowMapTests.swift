#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import Graphs
    import Testing

    struct EdgeFlowMapTests {
        // Recreate a result using only the public initializer available to custom strategies.
        private struct Copy<G: IncidenceGraph & EdgeListGraph & VertexListGraph>: MaximumFlowAlgorithm
        where G.VertexDescriptor: Hashable, G.EdgeDescriptor: Hashable {
            typealias Graph = G
            typealias Flow = Int
            typealias Event = Never
            var onStart: () -> Void = {}

            func maximumFlow(
                from source: G.VertexDescriptor,
                to sink: G.VertexDescriptor,
                in graph: G,
                observation: AlgorithmObservation<Never>?
            ) -> MaximumFlowResult<G.VertexDescriptor, G.EdgeDescriptor, Int> {
                onStart()
                let result = graph.flow(from: source, to: sink).maximum(capacity: .uniform(1))
                return .init(
                    flowValue: result.flowValue,
                    edgeFlows: result.edgeFlows,
                    residualCapacities: result.residualCapacities,
                    cutEdges: result.cutEdges,
                    sourceSideVertices: result.sourceSideVertices,
                    sinkSideVertices: result.sinkSideVertices
                )
            }
        }

        private final class SinglePass: IncidenceGraph, EdgeListGraph, VertexListGraph {
            var listings = 0
            func vertices() -> [Int] { [0, 1] }
            func edges() -> [Int] {
                listings += 1
                return listings == 1 ? [0, 0, 1] : []
            }
            func outgoingEdges(of vertex: Int) -> [Int] { vertex == 0 ? [0, 0] : [1] }
            func source(of edge: Int) -> Int? { edge }
            func destination(of edge: Int) -> Int? { 1 - edge }
        }

        @Test func cancelledFlowCopySkipsTheStrategy() async throws {
            try await Task {
                let graph = SinglePass()
                let view = try graph.withTaskCancellation { $0 }
                var calls = 0
                var stored = DictionaryPropertyMap<Int, Int>(defaultValue: -1)
                withUnsafeCurrentTask { $0?.cancel() }
                let stopped = Copy<CancellableGraphView<SinglePass>>(onStart: { calls += 1 })
                #expect(view.flow(from: 0, to: 1).maximum(storingEdgeFlowsIn: &stored, using: stopped) == 0)
                #expect(calls == 0 && stored[0] == -1)
                let ordinary = Copy<SinglePass>(onStart: { calls += 1 })
                #expect(graph.flow(from: 0, to: 1).maximum(storingEdgeFlowsIn: &stored, using: ordinary) == 2)
                #expect(calls == 1 && stored[0] == 2)
            }.value
        }

        @Test func resultAdapterWritesTotalsWithoutRepeatingTheListing() {
            let graph = SinglePass()
            var stored = DictionaryPropertyMap<Int, Int>(defaultValue: -1)
            let total = graph.flow(from: 0, to: 1).maximum(storingEdgeFlowsIn: &stored, using: Copy<SinglePass>())
            #expect(total == 2)
            #expect(stored[0] == 2)
            #expect(stored[1] == 0)
            #expect(graph.listings == 1)
        }

        @Test func resultAdapterWritesBothIncidencesOfAnUndirectedEdge() throws {
            var base = WeightedGraph<Int, Int>()
            base.addEdge(from: 1, to: 0, value: 1)
            typealias Roads = UndirectedGraphView<WeightedGraph<Int, Int>>
            let graph = base.undirected()
            var stored = DictionaryPropertyMap<Roads.EdgeDescriptor, Int>(defaultValue: -1)
            let total = graph.flow(from: 0, to: 1).maximum(storingEdgeFlowsIn: &stored, using: Copy<Roads>())
            let forward = try #require(graph.outgoingEdges(of: 0).first { _ in true })
            let backward = try #require(graph.outgoingEdges(of: 1).first { _ in true })
            #expect(total == 1)
            #expect(stored[forward] == 1)
            #expect(stored[backward] == 0)
        }

        @Test func writesFlowsForOutgoingOnlyNetworks() {
            let graph = InlineGraph(edges: [(0, 1), (1, 2)])
            var flows = DictionaryPropertyMap<SimpleEdge<Int>, Double>(defaultValue: -1)
            let total = graph.flow(from: 0, to: 2).maximum(capacity: .uniform(0.5), storingEdgeFlowsIn: &flows)
            #expect(total == 0.5 && graph.edges().allSatisfy { flows[$0] == 0.5 })
            #expect(flows[SimpleEdge(source: 1, destination: 0)] == -1)
        }

        @Test func writesFlowsByOriginalEdgeAcrossStrategies() throws {
            var graph = AdjacencyList()
            let source = graph.addVertex()
            let joint = graph.addVertex()
            let sink = graph.addVertex()
            func pipe(from start: AdjacencyList.VertexDescriptor, to end: AdjacencyList.VertexDescriptor) throws -> AdjacencyList.EdgeDescriptor {
                let edge = graph.addEdge(from: start, to: end)
                return try #require(edge)
            }
            let first = try pipe(from: source, to: joint)
            let second = try pipe(from: source, to: joint)
            let outlet = try pipe(from: joint, to: sink)
            let opposite = try pipe(from: sink, to: joint)
            let capacities = DictionaryPropertyMap([first: 2, second: 3, outlet: 5, opposite: 8], defaultValue: 0)
            var loads = DictionaryPropertyMap<AdjacencyList.EdgeDescriptor, Int>(defaultValue: -1)
            let total = graph.flow(from: source, to: sink).maximum(capacity: .map(capacities), storingEdgeFlowsIn: &loads)
            #expect(total == 5)
            #expect(loads[first] == 2 && loads[second] == 3 && loads[outlet] == 5 && loads[opposite] == 0)

            func check(_ algorithm: some MaximumFlowAlgorithm<AdjacencyList, Int>) {
                loads[opposite] = 9
                let full = graph.flow(from: source, to: sink).maximum(using: algorithm)
                let value = graph.flow(from: source, to: sink).maximum(storingEdgeFlowsIn: &loads, using: algorithm)
                #expect(value == full.flowValue)
                #expect(graph.edges().allSatisfy { loads[$0] == full.flow(through: $0) })
            }
            check(.dinic(capacity: .map(capacities)))
            check(.fordFulkerson(capacity: .map(capacities)))
        }
    }
#endif
